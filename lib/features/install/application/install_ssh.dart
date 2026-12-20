import 'package:fav/core/utils/shell_quote.dart';
import 'package:fav/features/install/domain/run_paths.dart';
import 'package:fav/features/install/domain/ssh_client.dart';

/// Runs a trusted installer shell command on an already connected client.
/// Null means direct execution. Never put the password in the command line.
Future<SshCommandResult> runInstallCommand(
  SshClient client,
  String command, {
  required String? sudoPassword,
}) {
  if (sudoPassword == null) return client.run(command);
  return client.run(
    "sudo -S -p '' -- sh -c ${shellSingleQuote(command)}",
    stdin: '$sudoPassword\n',
  );
}

const _exitSentinel = '---WG-EXIT---';

/// Polling requires a complete response. Recovery can also inspect partial
/// state when deciding whether to resume an interrupted installation.
typedef RunFileOutput = ({String stateRaw, String exitRaw, bool isFramed});

/// Reads both files in one SSH request, leaving retry policy to the caller.
Future<RunFileOutput> readRunFiles(
  SshClient client,
  RunPaths paths, {
  required String? sudoPassword,
}) async {
  final result = await runInstallCommand(
    client,
    'cat ${shellSingleQuote(paths.statePath)} 2>/dev/null; '
    "echo '$_exitSentinel'; "
    'cat ${shellSingleQuote(paths.exitPath)} 2>/dev/null',
    sudoPassword: sudoPassword,
  );
  final parts = result.stdout.split(_exitSentinel);
  final exit = parts.length > 1 ? parts.last.trim() : '';
  if (exit.isNotEmpty &&
      (parts.length != 2 ||
          !RegExp(r'^[0-9]{1,3}$').hasMatch(exit) ||
          int.parse(exit) > 255)) {
    // Invalid evidence of termination cannot authorize teardown or cleanup.
    throw const FormatException('invalid installer exit status');
  }
  return (stateRaw: parts.first, exitRaw: exit, isFramed: parts.length == 2);
}
