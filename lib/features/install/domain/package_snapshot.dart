import 'package:meta/meta.dart';

/// Explicit packages requested by the installer, excluding transitive deps.
const installerPackages = <String>{
  'wireguard',
  'wireguard-tools',
  'iptables',
  'sudo',
  'python3',
  'iproute2',
  'iputils-ping',
};

/// Only the optional hardening step requests fail2ban.
Set<String> packagesForInstall({required bool hardening}) => {
  ...installerPackages,
  if (hardening) 'fail2ban',
};

/// A read-only observation. A change during a run does not establish ownership.
enum PackageChange {
  /// One or both observations are missing.
  unknown,

  /// Installed at the first observation and still the same version.
  unchanged,

  /// Already present, with a different version at the second observation.
  versionChanged,

  /// Absent before, installed afterwards.
  appeared,

  /// Present before, no longer installed afterwards.
  disappeared,

  /// Absent at both observations.
  absent,
}

/// A complete observation for the selected package set. A null value means
/// absent, whereas a missing snapshot means that the observation failed.
@immutable
class PackageSnapshot {
  const PackageSnapshot._(this.versions);

  /// Installed versions or explicit absences for all observed package names.
  final Map<String, String?> versions;

  static final _version = RegExp(r'^[0-9][0-9A-Za-z.+:~-]{0,127}$');

  /// Shared boundary for dpkg and APT observations.
  static bool validVersion(String value) => _version.hasMatch(value);

  /// Reject incomplete or malformed observations, including restored data.
  static PackageSnapshot? parse(Object? raw, {required bool hardening}) {
    final names = packagesForInstall(hardening: hardening);
    if (raw is! Map || raw.length != names.length) return null;
    final result = <String, String?>{};
    for (final name in names) {
      if (!raw.containsKey(name)) return null;
      final version = raw[name];
      if (version != null && (version is! String || !validVersion(version))) {
        return null;
      }
      result[name] = version as String?;
    }
    return PackageSnapshot._(Map.unmodifiable(result));
  }

  /// Compare just one package, without assuming that versions are ordered.
  static PackageChange compare(
    String name,
    PackageSnapshot? before,
    PackageSnapshot? after,
  ) {
    if (before == null ||
        after == null ||
        !before.versions.containsKey(name) ||
        !after.versions.containsKey(name)) {
      return PackageChange.unknown;
    }
    final old = before.versions[name];
    final current = after.versions[name];
    if (old == null) {
      return current == null ? PackageChange.absent : PackageChange.appeared;
    }
    if (current == null) return PackageChange.disappeared;
    return current == old
        ? PackageChange.unchanged
        : PackageChange.versionChanged;
  }

  @override
  bool operator ==(Object other) =>
      other is PackageSnapshot &&
      other.versions.length == versions.length &&
      versions.entries.every((e) => other.versions[e.key] == e.value);

  @override
  int get hashCode => Object.hashAll(versions.values);
}
