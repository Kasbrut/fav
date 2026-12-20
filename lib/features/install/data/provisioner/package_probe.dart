import 'package:fav/features/install/domain/package_snapshot.dart';
import 'package:fav/features/install/domain/ssh_client.dart';

const _end = '---FAV-PACKAGES-END---';

/// Filter on the host. A complete query and the dpkg record are required
/// before treating a missing package as absent. No sudo or APT operations.
String _query(Set<String> names) =>
    '''
{ LC_ALL=C dpkg-query -W -f='\${Package}\\t\${db:Status-Status}\\t\${Version}\\n' &&
  echo $_end; } | awk -F '\\t' -v wanted="${names.join(' ')}" '
BEGIN { n = split(wanted, names, " "); for (i=1; i<=n; i++) keep[names[i]]=1 }
\$1 == "dpkg" && \$2 == "installed" { valid=1 }
\$1 in keep { print }
\$0 == "$_end" && valid { print }
'
''';

/// Inventory failures must not hide a successful install or prevent recovery.
/// Never persist raw SSH output, unknown package names or error messages.
Future<PackageSnapshot?> readPackageSnapshot(
  SshClient client, {
  required bool hardening,
}) async {
  final names = packagesForInstall(hardening: hardening);
  try {
    final result = await client
        .run(_query(names))
        .timeout(const Duration(seconds: 5));
    if (result.exitCode != 0 && result.exitCode != -1) return null;
    if (result.stdout.length > 4096 || result.stderr.isNotEmpty) return null;
    final lines = result.stdout.trimRight().split('\n');
    if (lines.removeLast() != _end) return null;
    final versions = <String, String?>{for (final name in names) name: null};
    final seen = <String>{};
    for (final line in lines) {
      final fields = line.split('\t');
      if (fields.length != 3 ||
          !names.contains(fields.first) ||
          !seen.add(fields.first)) {
        return null;
      }
      switch (fields[1]) {
        case 'installed':
          versions[fields.first] = fields.last;
        case 'not-installed':
        case 'config-files':
          break;
        default:
          // An unpacked or half-configured package is not absent.
          return null;
      }
    }
    return PackageSnapshot.parse(versions, hardening: hardening);
  } on Object {
    return null;
  }
}
