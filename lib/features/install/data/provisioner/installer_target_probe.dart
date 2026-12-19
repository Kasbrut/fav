import 'package:fav/core/errors/app_exception.dart';
import 'package:fav/features/install/domain/installer_release.dart';
import 'package:fav/features/install/domain/ssh_client.dart';
import 'package:fav/features/servers/data/probe_parsers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Read only the OS identity on the connection that will stage the scripts.
/// Some SSH servers omit the exit status. Require a complete response even
/// when both fields appeared before the connection was interrupted.
Future<InstallerTarget> readInstallerTarget(SshClient client) async {
  const end = '---FAV-OS-END---';
  final result = await client.run(
    r"cat /etc/os-release && printf '\n---FAV-OS-END---\n'",
  );
  final lines = result.stdout.trimRight().split('\n');
  if ((result.exitCode != 0 && result.exitCode != -1) ||
      lines.last != end ||
      lines.where((line) => line == end).length != 1) {
    throw const AppException(ErrorCode.sysTargetUnverified);
  }
  final keys = lines.map((line) => line.split('=').first.trim());
  for (final key in ['ID', 'VERSION_ID']) {
    if (keys.where((name) => name == key).length != 1) {
      throw const AppException(ErrorCode.sysTargetUnverified);
    }
  }
  final release = parseOsRelease(result.stdout);
  final id = release['ID'] ?? '';
  final version = release['VERSION_ID'] ?? '';
  if (id.isEmpty || version.isEmpty) {
    throw const AppException(ErrorCode.sysTargetUnverified);
  }
  if (!supportsInstallation(id, version)) {
    throw const AppException(ErrorCode.sysUnsupportedDistro);
  }
  return (id: id, version: version);
}

/// Always invoke the reader again after reconnecting. Never cache its result.
final installerTargetProbeProvider =
    Provider<Future<InstallerTarget> Function(SshClient)>(
      (ref) => readInstallerTarget,
    );
