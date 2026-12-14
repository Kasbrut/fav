import 'package:fav/features/install/application/install_ssh.dart';
import 'package:fav/features/install/domain/run_paths.dart';
import 'package:fav/features/install/domain/ssh_client.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/recording_ssh_client.dart';

void main() {
  const paths = RunPaths('run-1');

  test('direct execution preserves the command and nonzero result', () async {
    const failure = SshCommandResult(stdout: 'out', stderr: 'err', exitCode: 3);
    final client = RecordingSshClient(onRun: (_) => failure);
    const command = "printf '%s' hello";
    final result = await runInstallCommand(client, command, sudoPassword: null);
    expect(result, same(failure));
    expect(client.runCommands, [command]);
    expect(client.runStdins, [null]);
  });

  test(
    'sudo quotes shell arguments and sends the password only on stdin',
    () async {
      final client = RecordingSshClient();
      const password = r"test '$ value";
      await runInstallCommand(client, "echo 'test'", sudoPassword: password);
      expect(
        client.runCommands.single,
        r"sudo -S -p '' -- sh -c 'echo '\''test'\'''",
      );
      expect(client.runCommands.single, isNot(contains(password)));
      expect(client.runStdins.single, '$password\n');
    },
  );

  test(
    'transport failures propagate without retry or closing the session',
    () async {
      final error = StateError('disconnected');
      final client = RecordingSshClient(onRun: (_) => throw error);
      await expectLater(
        readRunFiles(client, paths, sudoPassword: 'test'),
        throwsA(same(error)),
      );
      expect(client.runCommands, hasLength(1));
      expect(client.closeCount, 0);
    },
  );

  test('one request reads both files and trims only the exit code', () async {
    final client = RecordingSshClient(
      onRun: (_) => const SshCommandResult(
        stdout: 'state\n---WG-EXIT---\n0\n',
        stderr: '',
        exitCode: 0,
      ),
    );
    final result = await readRunFiles(client, paths, sudoPassword: null);
    expect(client.runCommands.single, contains(paths.statePath));
    expect(client.runCommands.single, contains(paths.exitPath));
    expect(result, (stateRaw: 'state\n', exitRaw: '0', isFramed: true));
  });

  test(
    'missing or repeated delimiters are not complete poll responses',
    () async {
      for (final raw in ['', 'state', 'state---WG-EXIT------WG-EXIT---']) {
        final client = RecordingSshClient(
          onRun: (_) => SshCommandResult(stdout: raw, stderr: '', exitCode: 1),
        );
        final result = await readRunFiles(client, paths, sudoPassword: null);
        expect(result.isFramed, isFalse);
        expect(result.exitRaw, isEmpty);
      }
    },
  );
}
