import 'dart:io';

import 'package:fav/features/install/data/provisioner/package_probe.dart';
import 'package:fav/features/install/data/run_mappers.dart';
import 'package:fav/features/install/domain/advanced_options.dart';
import 'package:fav/features/install/domain/install_run.dart';
import 'package:fav/features/install/domain/package_snapshot.dart';
import 'package:fav/features/install/domain/ssh_client.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/recording_ssh_client.dart';

void main() {
  const end = '---FAV-PACKAGES-END---';
  Future<PackageSnapshot?> read(String output, {int exit = 0}) =>
      readPackageSnapshot(
        RecordingSshClient(
          onRun: (_) =>
              SshCommandResult(stdout: output, stderr: '', exitCode: exit),
        ),
        hardening: false,
      );

  test(
    'unknown, partial or malformed data is never proof of absence',
    () async {
      for (final data in [
        '',
        'sudo\tinstalled\t1.2\n',
        'sudo\thalf-installed\t1.0\n$end',
        'unrelated\tinstalled\t1.0\n$end',
        'fail2ban\tinstalled\t1.0\n$end',
        'sudo\tinstalled\t1\nsudo\tinstalled\t2\n$end',
        'sudo\tinstalled\t1 secret\n$end',
        '$end\nextra',
      ]) {
        expect(await read(data), isNull);
      }
      expect(await read(end, exit: 2), isNull);
      expect(
        await readPackageSnapshot(
          RecordingSshClient(onRun: (_) => throw StateError('offline')),
          hardening: true,
        ),
        isNull,
      );
    },
  );

  test(
    'round trip preserves versions and unknown legacy observations',
    () async {
      final before = await read(
        'sudo\tinstalled\t1:1.9-2+deb12u1\n'
        'wireguard\tconfig-files\t1\niptables\tinstalled\t1.2\n$end',
      );
      final after = await read(
        'sudo\tinstalled\t1:1.9-3~rc1\n'
        'wireguard\tinstalled\t1\n$end',
        exit: -1,
      );
      final run = InstallRun(
        runId: 'demo',
        serverId: 'test',
        status: RunStatus.success,
        steps: const [],
        scriptWasModified: false,
        startedAt: DateTime.utc(2026),
        options: const AdvancedOptions(),
        packagesBefore: before,
        packagesAfter: after,
      );
      final data = runToMap(run.copyWith());
      final restored = runFromMap(data);
      expect(restored, run);
      expect(restored.packageChange('sudo'), PackageChange.versionChanged);
      expect(restored.packageChange('wireguard'), PackageChange.appeared);
      expect(restored.packageChange('iptables'), PackageChange.disappeared);
      expect(restored.packageChange('python3'), PackageChange.absent);
      data.remove('packagesBefore');
      expect(runFromMap(data).packageChange('sudo'), PackageChange.unknown);
      data['packagesBefore'] = {'sudo': '1'};
      expect(runFromMap(data).packagesBefore, isNull);
    },
  );

  test('the inventory follows the scripts’ explicit package list', () {
    Set<String> packages(String file) => File('lib/assets/scripts/$file')
        .readAsLinesSync()
        .singleWhere((l) => l.contains('apt_get install '))
        .trim()
        .split(' ')
        .skip(2)
        .where((s) => !s.startsWith('-'))
        .toSet();
    final common = packages('common/modules/10_install_pkgs.sh');
    expect(packagesForInstall(hardening: false), common);
    expect(packagesForInstall(hardening: true), {
      ...common,
      ...packages('common/modules/80_hardening.sh'),
    });
  });

  test(
    'shell filters on host and fails closed on broken dpkg queries',
    () async {
      final dir = Directory.systemTemp.createTempSync('fav-dpkg-');
      addTearDown(() => dir.deleteSync(recursive: true));
      final stub = File('${dir.path}/dpkg-query')
        ..writeAsStringSync(r'''
#!/bin/sh
printf 'dpkg\tinstalled\t1.2\nother\tinstalled\t1.3\n'
printf 'wireguard-tools\tinstalled\t1.0\nfail2ban\tinstalled\t2.0\n'
exit "$PROBE_STATUS"
''');
      await Process.run('chmod', ['700', stub.path]);
      for (final code in [0, 1]) {
        for (final hardening in [false, true]) {
          final client = RecordingSshClient(
            onRun: (command) async {
              final result = await Process.run(
                '/bin/sh',
                ['-c', command],
                environment: {
                  'PATH': '${dir.path}:/usr/bin:/bin',
                  'PROBE_STATUS': '$code',
                },
              );
              return SshCommandResult(
                stdout: result.stdout as String,
                stderr: result.stderr as String,
                exitCode: result.exitCode,
              );
            },
          );
          final snapshot = await readPackageSnapshot(
            client,
            hardening: hardening,
          );
          if (code != 0) {
            expect(snapshot, isNull);
          } else {
            expect(snapshot!.versions['wireguard-tools'], '1.0');
            expect(snapshot.versions.containsKey('fail2ban'), hardening);
            expect(snapshot.versions.containsKey('other'), isFalse);
          }
        }
      }
    },
    skip: Platform.isWindows,
  );
}
