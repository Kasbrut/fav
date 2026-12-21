import 'package:fav/features/install/data/provisioner/package_probe.dart';
import 'package:fav/features/install/domain/package_snapshot.dart';
import 'package:fav/features/install/domain/ssh_client.dart';

/// Result at observation time. No inference about package ownership.
typedef PackageUpdates = ({
  PackageSnapshot installed,
  Map<String, String> candidates,
  Set<String> newer,
  Duration? indexAge,
});

/// Common rules for presenting policy and deciding whether to simulate.
extension PackagePolicy on PackageUpdates {
  /// Conservative freshness threshold, independent of check frequency.
  static const maxAge = Duration(days: 1);

  /// Both simulation and diagnostics need a complete, fresh observation.
  bool get reliable {
    final age = indexAge;
    return age != null && !age.isNegative && age <= maxAge && !partial;
  }

  /// Every installed target needs an index-backed version.
  bool get partial =>
      candidates.isEmpty ||
      installed.versions.entries.any(
        (entry) => entry.value != null && !candidates.containsKey(entry.key),
      );
}

const _end = 'FAV-APT-END';

// Disable persistent APT caches even on root sessions. Only consider a
// candidate backed by a Packages index, never /var/lib/dpkg/status alone.
// Compare on the server to preserve Debian epoch, revision and tilde rules.
String _policy(List<String> names) =>
    '''
export LC_ALL=C
policy=\$(apt-cache -o Dir::Cache::pkgcache= -o Dir::Cache::srcpkgcache= policy ${names.join(' ')}) || exit 1
'''
    r"""
stamp=$(stat -c %Y /var/lib/apt/periodic/update-success-stamp 2>/dev/null) || stamp=0
now=$(date +%s) || exit 1
printf '%s %s\n' "$now" "$stamp"
printf '%s\n' "$policy" | awk '
/^[^ ]+:$/ { name=substr($1,1,length($1)-1); matchVer=0; next }
$1=="Installed:" { installed=$2; next }
$1=="Candidate:" { candidate=$2; next }
$1=="***" { matchVer=("v"$2=="v"candidate); next }
NF==2 && $2 ~ /^-?[0-9]+$/ { matchVer=("v"$1=="v"candidate); next }
matchVer && $NF=="Packages" { print name,installed,candidate; matchVer=0 }
' | while read -r name installed candidate; do
  if dpkg --compare-versions "$candidate" gt "$installed"; then
    newer=1
  else
    [ "$?" = 1 ] || exit 1
    newer=0
  fi
  printf '%s %s %s %s\n' "$name" "$installed" "$candidate" "$newer"
done && echo FAV-APT-END
""";

/// Read installed packages first. If APT fails, retain the dpkg observation.
Future<PackageUpdates?> readPackageUpdates(
  SshClient client, {
  required bool hardening,
}) async {
  final installed = await readPackageSnapshot(client, hardening: hardening);
  if (installed == null) return null;
  final names = installed.versions.keys
      .where((key) => installed.versions[key] != null)
      .toList();
  final fallback = (
    installed: installed,
    candidates: const <String, String>{},
    newer: const <String>{},
    indexAge: null,
  );
  if (names.isEmpty) return fallback;
  try {
    final result = await client
        .run(_policy(names))
        .timeout(const Duration(seconds: 5));
    if ((result.exitCode != 0 && result.exitCode != -1) ||
        result.stderr.isNotEmpty ||
        result.stdout.length > 4096) {
      return fallback;
    }
    final lines = result.stdout.trimRight().split('\n');
    if (lines.removeLast() != _end || lines.isEmpty) return fallback;
    final times = lines.removeAt(0).split(' ');
    if (times.length != 2) return fallback;
    final now = int.parse(times.first);
    final stamp = int.parse(times.last);
    final age = stamp > 0 && stamp <= now && now < 10000000000
        ? Duration(seconds: now - stamp)
        : null;
    final candidates = <String, String>{};
    final newer = <String>{};
    for (final line in lines) {
      final fields = line.split(' ');
      if (fields.length != 4) return fallback;
      final [name, current, candidate, flag] = fields;
      if (installed.versions[name] != current ||
          candidates.containsKey(name) ||
          !PackageSnapshot.validVersion(candidate) ||
          (flag != '0' && flag != '1') ||
          (flag == '1' && candidate == current)) {
        return fallback;
      }
      candidates[name] = candidate;
      if (flag == '1') newer.add(name);
    }
    return (
      installed: installed,
      candidates: Map<String, String>.unmodifiable(candidates),
      newer: Set<String>.unmodifiable(newer),
      indexAge: age,
    );
  } on Object {
    return fallback;
  }
}
