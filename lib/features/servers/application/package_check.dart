import 'package:fav/core/diagnostics/diagnostic_event.dart';
import 'package:fav/core/utils/app_logger.dart';
import 'package:fav/features/install/domain/installer_release.dart';
import 'package:fav/features/install/domain/ssh_client.dart';
import 'package:fav/features/servers/data/package_simulation.dart';
import 'package:fav/features/servers/data/package_updates.dart';
import 'package:fav/features/servers/domain/server.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

/// Bind the in-memory result to the installation and authenticated endpoint.
typedef PackageScope = ({
  String id,
  String host,
  int port,
  String? pin,
  InstallerTarget target,
  DateTime installedAt,
  bool hardening,
});

/// Keep legacy management available even on unsupported releases.
PackageScope? packageScope(Server server) {
  final metadata = server.metadata;
  final installation = server.installation;
  if (metadata == null ||
      installation == null ||
      !supportsInstallation(metadata.osId, metadata.osVersion)) {
    return null;
  }
  return (
    id: server.id,
    host: server.host,
    port: server.sshPort,
    pin: server.pinnedHostKey?.fingerprint,
    target: (id: metadata.osId, version: metadata.osVersion),
    installedAt: installation.installedAt,
    hardening: installation.hardeningApplied,
  );
}

/// Null data means dpkg could not be read, never "up to date".
typedef PackageCheck = ({
  DateTime checkedAt,
  PackageUpdates? data,
  PackageSimulation simulation,
});

/// Only the typed outcome leaves the package check. Both simulations use the
/// same vocabulary, with an explicit phase to distinguish their scopes.
DiagnosticEvent simulationEvent(
  PackageSimulation result, {
  required bool system,
}) => DiagnosticEvent(switch (result) {
  PackageSimulation.none => DiagnosticKind.aptEmpty,
  PackageSimulation.incomplete => DiagnosticKind.aptIncomplete,
  PackageSimulation.busy => DiagnosticKind.aptBusy,
  PackageSimulation.held => DiagnosticKind.aptHeld,
  PackageSimulation.changed => DiagnosticKind.aptChanged,
  PackageSimulation.unavailable => DiagnosticKind.aptUnavailable,
  PackageSimulation.matched => DiagnosticKind.aptMatched,
}, phase: system ? AptPhase.systemPreview : AptPhase.check);

/// Session-only throttle. A retry never opens another SSH connection.
class PackageCheckController extends Notifier<PackageCheck?> {
  /// One controller per endpoint.
  PackageCheckController(this.scope);

  /// Bound installation.
  final PackageScope scope;
  bool _running = false;

  @override
  PackageCheck? build() => null;

  /// Use the caller's existing connection before it closes.
  Future<void> check(SshClient client, {DateTime Function()? clock}) async {
    if (_running) return;
    final now = (clock ?? DateTime.now)().toUtc();
    final last = state;
    if (last != null) {
      final elapsed = now.difference(last.checkedAt);
      final delay = last.data == null
          ? const Duration(minutes: 1)
          : const Duration(minutes: 15);
      if (!elapsed.isNegative && elapsed < delay) return;
    }
    _running = true;
    try {
      final data = await readPackageUpdates(client, hardening: scope.hardening);
      if (!ref.mounted) return;
      final simulation = data == null
          ? PackageSimulation.incomplete
          : await simulatePackageUpdates(client, data);
      if (ref.mounted) {
        // A simulation with no candidate may still lack reliable indexes.
        simulationEvent(
          data?.reliable == true ? simulation : PackageSimulation.incomplete,
          system: false,
        ).record(ref.read(loggerProvider));
        state = (checkedAt: now, data: data, simulation: simulation);
      }
    } finally {
      _running = false;
    }
  }
}

/// Shared by system refresh and the server detail card.
final NotifierProviderFamily<
  PackageCheckController,
  PackageCheck?,
  PackageScope
>
packageCheckProvider =
    NotifierProvider.family<
      PackageCheckController,
      PackageCheck?,
      PackageScope
    >(PackageCheckController.new);
