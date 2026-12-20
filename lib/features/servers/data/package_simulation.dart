import 'package:fav/features/install/domain/package_snapshot.dart';
import 'package:fav/features/install/domain/ssh_client.dart';
import 'package:fav/features/servers/data/package_updates.dart';

/// Historical simulation only. This is never permission to apply a plan.
enum PackageSimulation {
  /// No update was observed.
  none,

  /// Missing, stale or incomplete policy.
  incomplete,

  /// A package manager held a lock during the check.
  busy,

  /// At least one requested package is held.
  held,

  /// The resolver proposed different versions or additional operations.
  changed,

  /// The simulation could not be verified.
  unavailable,

  /// All requested transitions matched at the time of the check.
  matched,
}

/// Never pass server-provided versions, names or labels to the shell.
/// The caller is the only owner of the SSH connection.
Future<PackageSimulation> simulatePackageUpdates(
  SshClient client,
  PackageUpdates updates,
) async {
  final names = updates.newer;
  if (names.isEmpty) return PackageSimulation.none;
  final age = updates.indexAge;
  if (age == null ||
      age.isNegative ||
      age > PackagePolicy.maxAge ||
      updates.partial) {
    return PackageSimulation.incomplete;
  }
  final targets = packagesForInstall(
    hardening: updates.installed.versions.containsKey('fail2ban'),
  ).where(names.contains).toList();
  if (targets.length != names.length ||
      targets.any(
        (n) =>
            updates.installed.versions[n] == null ||
            updates.candidates[n] == updates.installed.versions[n],
      )) {
    return PackageSimulation.changed;
  }
  try {
    final result = await client
        .run(_command(targets))
        .timeout(const Duration(seconds: 8));
    if ((result.exitCode != 0 && result.exitCode != -1) ||
        result.stderr.isNotEmpty ||
        result.stdout.length > 4096) {
      return PackageSimulation.unavailable;
    }
    final lines = result.stdout.trimRight().split('\n');
    if (lines.removeLast() != 'FAV-SIM-END') {
      return PackageSimulation.unavailable;
    }
    if (lines.length == 1) {
      switch (lines.single) {
        case 'BUSY':
          return PackageSimulation.busy;
        case 'HELD':
          return PackageSimulation.held;
        case 'CHANGED':
          return PackageSimulation.changed;
      }
    }
    final pending = targets.toSet();
    for (final line in lines) {
      final fields = line.split(' ');
      if (fields.length != 3 ||
          !pending.remove(fields.first) ||
          fields[1] != updates.installed.versions[fields.first] ||
          fields.last != updates.candidates[fields.first]) {
        return PackageSimulation.changed;
      }
    }
    return pending.isEmpty
        ? PackageSimulation.matched
        : PackageSimulation.changed;
  } on Object {
    return PackageSimulation.unavailable;
  }
}

// APT simulation itself ignores locks. Inspect the guest's kernel lock table
// before and after without opening lock files for writing. Do not return
// repository locations, process details or arbitrary resolver messages.
String _command(List<String> targets) =>
    "LC_ALL=C /usr/bin/python3 -IBS - ${targets.join(' ')} <<'FAV_SIM'\n"
    r'''
import os, re, subprocess, sys
names = sys.argv[1:]

def finish(reason):
    print(reason)
    print("FAV-SIM-END")
    sys.exit(0)

def check_locks():
    watched = set()
    for path in ("/var/lib/dpkg/lock", "/var/lib/dpkg/lock-frontend",
                 "/var/lib/apt/lists/lock", "/var/cache/apt/archives/lock"):
        info = os.stat(path)
        watched.add((os.major(info.st_dev), os.minor(info.st_dev), info.st_ino))
    with open("/proc/locks") as locks:
        for line in locks:
            dev = line.replace("-> ", "").split()[5].split(":")
            if (int(dev[0],16), int(dev[1],16), int(dev[2])) in watched:
                finish("BUSY")

def read(args):
    p = subprocess.run(args, capture_output=True, timeout=5)
    if p.returncode or p.stderr:
        sys.exit(1)
    return p.stdout.decode().splitlines()

check_locks()
if names:
    states = read(["/usr/bin/dpkg-query", "-W", "-f=${db:Status-Want}\n", *names])
    if "hold" in states:
        finish("HELD")
    if states != ["install"] * len(names):
        finish("CHANGED")
action = ["--only-upgrade", "install", *names] if names else ["upgrade"]
lines = read(["/usr/bin/apt-get", "-s", "-qq", "--no-remove", "-o", "APT::Get::Upgrade-Allow-New=false",
              "-o", "Dir::Cache::pkgcache=", "-o", "Dir::Cache::srcpkgcache=",
              "-o", "APT::Get::Show-User-Simulation-Note=false", *action])
check_locks()
installed, configured = {}, set()
for line in lines:
    # APT can append a bracketed list of temporarily broken dependencies
    # while ordering a batch. Still require every final Conf and exit 0.
    if not names:
        line = re.sub(r"(?: +\[[a-zA-Z0-9.+: _-]*\])+ *$", "", line)
    inst = re.fullmatch(r"Inst (\S+) \[([^\s\]]+)\] \(([^\s)]+)(?: [^()]*)?\)", line)
    conf = re.fullmatch(r"Conf (\S+) \(([^\s)]+)(?: [^()]*)?\)", line)
    if inst:
        name, old, new = inst.groups()
        if (names and name not in names) or name in installed or old == new:
            finish("CHANGED")
        installed[name] = (old, new)
    elif conf:
        name, new = conf.groups()
        if name not in installed or name in configured or installed[name][1] != new:
            finish("CHANGED")
        configured.add(name)
    else:
        finish("CHANGED")
if configured != set(names or installed) or len(installed) > 512:
    finish("CHANGED")
for name in names or sorted(installed):
    print(name, *installed[name])
print("FAV-SIM-END")
FAV_SIM
''';

/// Read-only output of a separate, explicitly requested apt-get upgrade.
typedef SystemPreview = ({
  PackageSimulation outcome,
  Map<String, ({String current, String candidate})> changes,
});

/// Never feed the output of this preview into a shell or the FAV plan.
Future<SystemPreview> previewSystemUpdates(SshClient client) async {
  const failed = (
    outcome: PackageSimulation.unavailable,
    changes: <String, ({String current, String candidate})>{},
  );
  try {
    final result = await client
        .run(_command(const []))
        .timeout(const Duration(seconds: 8));
    if ((result.exitCode != 0 && result.exitCode != -1) ||
        result.stderr.isNotEmpty ||
        result.stdout.length > 65536) {
      return failed;
    }
    final lines = result.stdout.trimRight().split('\n');
    if (lines.removeLast() != 'FAV-SIM-END' || lines.length > 512) {
      return failed;
    }
    if (lines.length == 1 && lines.single == 'BUSY') {
      return (outcome: PackageSimulation.busy, changes: failed.changes);
    }
    final changes = <String, ({String current, String candidate})>{};
    final row = RegExp(
      '^([a-z0-9][a-z0-9+.-]+(?::[a-z0-9-]+)?) '
      r'([0-9][A-Za-z0-9.+:~-]*) ([0-9][A-Za-z0-9.+:~-]*)$',
    );
    for (final line in lines) {
      final match = row.firstMatch(line);
      if (match == null ||
          changes.containsKey(match[1]) ||
          match[2] == match[3]) {
        return failed;
      }
      changes[match[1]!] = (current: match[2]!, candidate: match[3]!);
    }
    return (
      outcome: changes.isEmpty
          ? PackageSimulation.none
          : PackageSimulation.matched,
      changes: changes,
    );
  } on Object {
    return failed;
  }
}
