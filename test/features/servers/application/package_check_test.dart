import 'dart:io';

import 'package:fav/core/utils/app_logger.dart';
import 'package:fav/features/install/domain/ssh_client.dart';
import 'package:fav/features/servers/application/package_check.dart';
import 'package:fav/features/servers/data/package_updates.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/capturing_logger.dart';
import '../../../support/recording_ssh_client.dart';
import '../../../support/server_fakes.dart';

const _inventory =
    'wireguard\tinstalled\t1:1.0~rc1\n'
    'sudo\tinstalled\t2\n---FAV-PACKAGES-END---';
const _policy = '10000 9000\nwireguard 1:1.0~rc1 1:1.0 1\nFAV-APT-END';
SshCommandResult _result(String value) =>
    SshCommandResult(stdout: value, stderr: '', exitCode: 0);
RecordingSshClient _client(String policy) => RecordingSshClient(
  onRun: (cmd) => _result(cmd.contains('dpkg-query') ? _inventory : policy),
);

void main() {
  test('only installed allowlisted names reach read-only APT', () async {
    final client = _client(_policy);
    final data = (await readPackageUpdates(client, hardening: false))!;
    expect(data.newer, {'wireguard'});
    expect(data.indexAge, const Duration(seconds: 1000));
    expect(data.candidates, {'wireguard': '1:1.0'});
    expect(client.runCommands.first, isNot(contains('fail2ban')));
    final cmd = client.runCommands.last;
    expect(cmd, contains('policy wireguard sudo)'));
    expect(cmd, isNot(contains('apt-get')));
    expect(cmd, isNot(contains('sudo ')));
    expect(client.uploads, isEmpty);
  });

  test(
    'partial or inconsistent results retain only installed versions',
    () async {
      for (final policy in [
        '',
        '10000 9999\nFAV-APT-END',
        _policy.replaceFirst('wireguard', 'other'),
        _policy.replaceFirst('1:1.0~rc1', '2'),
        _policy.replaceFirst('1:1.0 1', 'secret 1'),
        _policy.replaceFirst(
          'FAV-APT-END',
          'wireguard 1:1.0~rc1 3 1\nFAV-APT-END',
        ),
        _policy.replaceFirst('FAV-APT-END', ''),
      ]) {
        final data = (await readPackageUpdates(
          _client(policy),
          hardening: true,
        ))!;
        expect(data.candidates, isEmpty);
        expect(data.installed.versions['sudo'], '2');
      }
      for (final stamp in ['0', '20000']) {
        expect(
          (await readPackageUpdates(
            _client(_policy.replaceFirst('9000', stamp)),
            hardening: false,
          ))!.indexAge,
          isNull,
        );
      }
    },
  );

  test('cache isolation, in-flight coalescing, expiry and recovery', () async {
    final server = hardenedServerWithAppKey().copyWith(
      metadata: testMetadata(),
    );
    expect(packageScope(testServer()), isNull);
    expect(
      packageScope(
        server.copyWith(metadata: testMetadata().copyWith(osVersion: '99')),
      ),
      isNull,
    );
    final scope = packageScope(server)!;
    final logs = CapturingLogOutput();
    final logger = capturingLogger(logs);
    addTearDown(logger.close);
    final c = ProviderContainer(
      overrides: [loggerProvider.overrideWithValue(logger)],
    );
    addTearDown(c.dispose);
    final provider = packageCheckProvider(scope);
    final controller = c.read(provider.notifier);
    final client = _client(_policy);
    var now = DateTime.utc(2026);
    Future<void> check() => controller.check(client, clock: () => now);
    await Future.wait([check(), check()]);
    await check();
    expect(client.runCommands, hasLength(2));
    expect(client.runCommands.first, contains('fail2ban'));
    expect(
      c.read(
        packageCheckProvider(packageScope(server.copyWith(host: 'other'))!),
      ),
      isNull,
    );
    now = now.add(const Duration(minutes: 15));
    await controller.check(RecordingSshClient(), clock: () => now);
    expect(c.read(provider)!.data, isNull);
    await check();
    expect(client.runCommands, hasLength(2));
    now = now.add(const Duration(minutes: 1));
    await check();
    expect(client.runCommands, hasLength(4));
    expect(logs.lines, List.filled(3, '[W]  aptIncomplete check'));
    expect(c.read(provider)!.data!.newer, {'wireguard'});
  });

  test(
    'POSIX filter ignores status-only candidates and strips repository details',
    () async {
      final client = _client(_policy);
      await readPackageUpdates(client, hardening: false);
      const fixtures = r"""
mockapt() {
cat <<'EOF'
wireguard:
  Installed: 1:1.0~rc1
  Candidate: 1:1.0
  Version table:
     1:1.0 500
        500 https://example.invalid release/main arm64 Packages
        500 https://mirror.invalid release/main arm64 Packages
 *** 1:1.0~rc1 100
        100 /var/lib/dpkg/status
sudo:
  Installed: 2
  Candidate: 2
  Version table:
 *** 2 100
        100 /var/lib/dpkg/status
EOF
}
dpkg() { [ "$*" = '--compare-versions 1:1.0 gt 1:1.0~rc1' ]; }
stat() { echo 9000; }
date() { echo 10000; }
""";
      final result = await Process.run('/bin/sh', [
        '-c',
        fixtures + client.runCommands.last.replaceFirst('apt-cache', 'mockapt'),
      ]);
      expect(result.exitCode, 0, reason: result.stderr.toString());
      expect(result.stdout, '$_policy\n');
    },
    skip: Platform.isWindows,
  );
}
