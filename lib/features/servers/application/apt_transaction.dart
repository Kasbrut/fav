import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:fav/core/diagnostics/diagnostic_event.dart';
import 'package:fav/core/utils/app_logger.dart';
import 'package:fav/features/install/application/install_ssh.dart';
import 'package:fav/features/install/application/ssh_auth_resolver.dart';
import 'package:fav/features/install/data/ssh/dart_ssh_client.dart';
import 'package:fav/features/install/domain/package_snapshot.dart';
import 'package:fav/features/install/domain/ssh_client.dart';
import 'package:fav/features/servers/application/package_check.dart';
import 'package:fav/features/servers/domain/server.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logger/logger.dart';
import 'package:uuid/uuid.dart';

/// Outcomes of the privileged worker. Unknown never permits an automatic retry.
enum AptState {
  /// No matching record remains on this host.
  idle,

  /// APT indexes are being refreshed.
  preparing,

  /// A server plan exists. Recovery alone never allows installation.
  ready,

  /// A confirmed update is running.
  applying,

  /// No upgrades are proposed.
  empty,

  /// The approved plan no longer matches.
  changed,

  /// Another package or server operation holds a lock.
  busy,

  /// An explicitly targeted package is held.
  held,

  /// Server or tunnel checks failed before or after installation.
  health,

  /// The worker failed before committing.
  failed,

  /// Completion could not be verified.
  unknown,

  /// Versions and services were checked after installation.
  done,

  /// The host signals a pending reboot.
  reboot;

  /// Whether to poll for completion.
  bool get running => this == preparing || this == applying;
}

/// Immutable view of the exact versions shown at confirmation.
typedef PackageChanges = Map<String, ({String current, String candidate})>;

/// Snapshot of a single maintenance operation.
class AptResult {
  /// Build a read-only outcome.
  const AptResult(this.state, {this.changes = const {}, this.lastSystem});

  /// Validate the reply against the active review.
  factory AptResult.parse(
    SshCommandResult result, {
    required String? id,
    required bool system,
    required Set<String> allowed,
  }) {
    const unknown = AptResult(AptState.unknown);
    if ((result.exitCode != 0 && result.exitCode != -1) ||
        result.stderr.isNotEmpty ||
        result.stdout.length > 72000) {
      return unknown;
    }
    try {
      final data = jsonDecode(result.stdout) as Map<String, dynamic>;
      final state = AptState.values.byName(data['state'] as String);
      if (!data.containsKey('request') &&
          (state == AptState.busy ||
              state == AptState.changed ||
              state == AptState.idle)) {
        return AptResult(state);
      }
      final request = data['request'] as Map<String, dynamic>;
      if (id == null) {
        // Recovery is observational. Never resurrect an approval.
        return AptResult(state, lastSystem: request['system'] as bool);
      }
      if (request['id'] != id || request['system'] != system) return unknown;
      if (state != AptState.ready) return AptResult(state);
      final raw = data['plan'] as Map<String, dynamic>;
      if (raw.isEmpty || raw.length > 512) return unknown;
      final rows = <String, ({String current, String candidate})>{};
      for (final entry in raw.entries) {
        if (!_name.hasMatch(entry.key) ||
            (!system && !allowed.contains(entry.key))) {
          return unknown;
        }
        if (entry.value case [final String current, final String candidate]
            when current != candidate &&
                PackageSnapshot.validVersion(current) &&
                PackageSnapshot.validVersion(candidate)) {
          rows[entry.key] = (current: current, candidate: candidate);
        } else {
          return unknown;
        }
      }
      return AptResult(state, changes: Map.unmodifiable(rows));
    } on Object {
      return unknown;
    }
  }

  /// Current stage or final result.
  final AptState state;

  /// Scope of a recovered operation, when known.
  final bool? lastSystem;

  /// Transitions available for a new approval.
  final PackageChanges changes;

  /// Fingerprint the exact ordered rows displayed to the user.
  String get digest => sha256
      .convert(
        utf8.encode(
          jsonEncode({
            for (final entry in changes.entries)
              entry.key: [entry.value.current, entry.value.candidate],
          }),
        ),
      )
      .toString();

  static final _name = RegExp(r'^[a-z0-9][a-z0-9+.-]+(?::[a-z0-9-]+)?$');
}

/// One scope and one nonce per review. Each stage authenticates afresh.
/// No credentials survive the caller and polling only reads status.
class AptTransaction {
  /// Bind this operation to one host and scope.
  AptTransaction(
    this.server, {
    required this.system,
    required this.resolve,
    required this.createClient,
    required this.script,
    Logger? logger,
  }) : _logger = logger ?? appLogger,
       _id = const Uuid().v4();

  /// Bound endpoint and installation.
  final Server server;

  /// Whether system-wide upgrades were requested.
  final bool system;

  /// Shared SSH authentication policy.
  final SshAuthResolver resolve;

  /// Create a fresh SSH connection, including postflight.
  final SshClient Function() createClient;

  /// Bundled worker, independent of user-edited install scripts.
  final Future<String> script;
  final Logger _logger;
  final String _id;
  AptResult? _ready;
  bool _started = false;
  bool _detached = false;

  /// Close the observation only. The service must finish dpkg safely.
  void detach() => _detached = true;

  /// Refresh indexes and build a single-use proposal.
  Future<AptResult> prepare(String? password) async {
    if (_started) return const AptResult(AptState.changed);
    _started = true;
    final result = await _run('prepare', password);
    if (result.state == AptState.ready) _ready = result;
    return result;
  }

  /// Consume the confirmed proposal even if SSH subsequently fails.
  Future<AptResult> apply(AptResult reviewed, String? password) async {
    if (!identical(_ready, reviewed)) return const AptResult(AptState.changed);
    _ready = null;
    return await _run('apply', password, digest: reviewed.digest);
  }

  /// Observe the latest operation without restoring approval.
  Future<AptResult> latest(String? password) => _run('status', password);

  Future<AptResult> _run(
    String action,
    String? password, {
    String? digest,
  }) async {
    final phase = switch (action) {
      'prepare' => AptPhase.prepare,
      'apply' => AptPhase.apply,
      'status' => AptPhase.status,
      _ => throw ArgumentError.value(action),
    };
    // Report only the final observation, including the fresh SSH postflight.
    // Never log a request, a plan, or an exception (even if polling fails).
    var kind = DiagnosticKind.aptUnknown;
    try {
      final result = await _execute(action, password, digest: digest);
      kind = switch (result.state) {
        AptState.empty => DiagnosticKind.aptEmpty,
        AptState.ready => DiagnosticKind.aptReady,
        AptState.changed => DiagnosticKind.aptChanged,
        AptState.busy => DiagnosticKind.aptBusy,
        AptState.held => DiagnosticKind.aptHeld,
        AptState.health => DiagnosticKind.aptHealth,
        AptState.failed => DiagnosticKind.aptFailed,
        AptState.done => DiagnosticKind.aptDone,
        AptState.reboot => DiagnosticKind.aptReboot,
        AptState.unknown ||
        AptState.idle ||
        AptState.applying ||
        AptState.preparing => DiagnosticKind.aptUnknown,
      };
      return result;
    } finally {
      DiagnosticEvent(kind, phase: phase).record(_logger);
    }
  }

  Future<AptResult> _execute(
    String action,
    String? password, {
    String? digest,
  }) async {
    final scope = packageScope(server);
    final installation = server.installation;
    if (scope == null ||
        installation == null ||
        (server.username != 'root' && (password == null || password.isEmpty))) {
      return const AptResult(AptState.failed);
    }
    final allowed = packagesForInstall(hardening: scope.hardening);
    final params = await resolve.resolve(server: server, password: password);
    final source = base64Encode(utf8.encode(await script));
    final request = {
      'action': action,
      'id': _id,
      'release': [scope.target.id, scope.target.version],
      'interface': installation.interfaceName,
      'port': installation.listenPort,
      'key': installation.serverPublicKey,
      'system': system,
      'packages': allowed.toList(),
      'digest': ?digest,
    };
    Future<AptResult> send(SshClient client, Map<String, Object> body) async {
      final payload = base64Encode(utf8.encode(jsonEncode(body)));
      final result = await runInstallCommand(
        client,
        "/usr/bin/python3 -I -c 'import sys,base64; "
        "exec(base64.b64decode(sys.argv[1]))' $source $payload",
        sudoPassword: server.username == 'root' ? null : password,
      );
      return AptResult.parse(
        result,
        id: action == 'status' ? null : _id,
        system: system,
        allowed: allowed,
      );
    }

    final client = createClient();
    try {
      await client.connect(params);
      var result = await send(client, request);
      final timer = Stopwatch()..start();
      while (!_detached &&
          result.state.running &&
          timer.elapsed < const Duration(minutes: 10)) {
        await Future<void>.delayed(const Duration(seconds: 3));
        if (_detached) break;
        result = await send(
          client,
          action == 'status' ? request : const {'action': 'status'},
        );
      }
      if (result.state.running) return const AptResult(AptState.unknown);
      if (action == 'apply' &&
          (result.state == AptState.done || result.state == AptState.reboot)) {
        final verify = createClient();
        try {
          await verify.connect(params);
          return await send(verify, const {'action': 'status'});
        } finally {
          await verify.close();
        }
      }
      return result;
    } finally {
      await client.close();
    }
  }
}

/// Factory for one maintenance dialog.
final aptTransactionProvider = Provider<AptTransaction Function(Server, bool)>((
  ref,
) {
  final logger = ref.watch(loggerProvider);
  final resolver = ref.watch(sshAuthResolverProvider);
  final create = ref.watch(sshClientFactoryProvider);
  return (server, system) => AptTransaction(
    server,
    system: system,
    resolve: resolver,
    logger: logger,
    createClient: create,
    script: rootBundle.loadString('lib/assets/maintenance/apt.py'),
  );
});
