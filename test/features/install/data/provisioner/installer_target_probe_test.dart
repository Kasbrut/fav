import 'package:fav/core/errors/app_exception.dart';
import 'package:fav/features/install/data/provisioner/installer_target_probe.dart';
import 'package:fav/features/install/domain/installer_release.dart';
import 'package:fav/features/install/domain/ssh_client.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/recording_ssh_client.dart';

void main() {
  const end = '---FAV-OS-END---';
  Future<InstallerTarget> read(String output, {int status = 0}) =>
      readInstallerTarget(
        RecordingSshClient(
          onRun: (command) {
            expect(command, startsWith('cat /etc/os-release &&'));
            return SshCommandResult(
              stdout: output,
              stderr: '',
              exitCode: status,
            );
          },
        ),
      );

  test('accepts each verified release with quoted versions', () async {
    for (final entry in installerReleases.entries) {
      for (final version in entry.value) {
        expect(await read('ID=${entry.key}\nVERSION_ID="$version"\n\n$end\n'), (
          id: entry.key,
          version: version,
        ));
      }
    }
  });

  test('rejects missing, truncated, ambiguous and failed reads', () async {
    for (final output in [
      '',
      'ID=ubuntu\n$end',
      'VERSION_ID=12\n$end',
      'ID=debian\nVERSION_ID=12',
      'ID=debian\nVERSION_ID=12\n$end\n$end',
      'ID=debian\nID=ubuntu\nVERSION_ID=24.04\n$end',
      'ID=debian\nVERSION_ID=12\nVERSION_ID=13\n$end',
    ]) {
      await expectLater(read(output), throwsA(isA<AppException>()));
    }
    await expectLater(
      read('ID=debian\nVERSION_ID=12\n$end', status: 1),
      throwsA(isA<AppException>()),
    );
    await expectLater(
      read('ID=ubuntu\nVERSION_ID=22.04\n$end'),
      throwsA(
        isA<AppException>().having(
          (e) => e.code,
          'code',
          ErrorCode.sysUnsupportedDistro,
        ),
      ),
    );
  });
}
