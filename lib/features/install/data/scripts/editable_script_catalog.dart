import 'package:fav/features/install/data/scripts/asset_script_repository.dart';
import 'package:fav/features/install/domain/installer_release.dart';
import 'package:fav/features/peers/data/peer_script_source.dart';

/// Relative paths of the peer-management scripts, expressed against the same
/// script root as [kScriptManifest] (e.g. `peers/peer_add.sh`).
///
/// They are bundled but live OUTSIDE the integrity-verified set
/// (`kBundledScriptHashes`) and are loaded by [PeerScriptSource], not the
/// installer bundle. They are unioned in here only so the script editor can
/// show and override them like every other file.
const String kPeerAddScript = 'peers/peer_add.sh';

/// Relative path of the peer-revoke script (see [kPeerAddScript]).
const String kPeerRevokeScript = 'peers/peer_revoke.sh';

/// Virtual installer folders and their parents in picker order. A null
/// parent means the folder inherits directly from the shared modules.
final Map<String, String?> scriptScopeFolders = Map.unmodifiable({
  for (final entry in installerReleases.entries) ...{
    entry.key: null,
    for (final version in entry.value) '${entry.key}/$version': entry.key,
  },
});

/// Only deployed module paths reach the server. Use the same folders for
/// editing and resolution, never create a scope from unchecked SSH text.
final Map<String, String> scopeParents = Map.unmodifiable({
  for (final folder in scriptScopeFolders.entries)
    for (final module in scopedModules)
      '${folder.key}/$module': folder.value == null
          ? module
          : '${folder.value}/$module',
});

/// Most specific first. A pending review must not silently fall through.
Iterable<String> scriptCandidates(String path) sync* {
  String? current = path;
  while (current != null) {
    yield current;
    current = scopeParents[current];
  }
}

/// Select the editor entry corresponding to an installation target.
String scriptForTarget(String path, InstallerTarget? target) {
  if (target == null || !scopedModules.contains(path)) return path;
  if (!supportsInstallation(target.id, target.version)) {
    throw ArgumentError.value(target, 'target');
  }
  return '${target.id}/${target.version}/$path';
}

/// Resolve the owner of the content shown for a logical editor path.
String scriptSourceFor(String path, bool Function(String) hasOverride) =>
    scriptCandidates(
      path,
    ).firstWhere(hasOverride, orElse: () => scriptCandidates(path).last);

/// Predict the effect of editing [path] without writing a customization.
/// More specific overrides take precedence even when awaiting review.
/// Releases outside the selected scope belong to neither list.
({List<InstallerTarget> affected, List<InstallerTarget> excluded})?
scriptEditImpact(String path, bool Function(String) hasOverride) {
  final module = scriptCandidates(path).last;
  if (!scopedModules.contains(module)) return null;
  final affected = <InstallerTarget>[];
  final excluded = <InstallerTarget>[];
  for (final entry in installerReleases.entries) {
    for (final version in entry.value) {
      final target = (id: entry.key, version: version);
      final leaf = scriptForTarget(module, target);
      if (!scriptCandidates(leaf).contains(path)) continue;
      final owner = scriptSourceFor(
        leaf,
        (candidate) => candidate == path || hasOverride(candidate),
      );
      (owner == path ? affected : excluded).add(target);
    }
  }
  return (affected: affected, excluded: excluded);
}

/// One source for the editor and all override lookups.
final List<ScriptEntry> editableScripts = List.unmodifiable([
  ...kInstallerEntries,
  for (final path in scopeParents.keys) ScriptEntry('scope/$path', path: path),
  const ScriptEntry(kPeerAddScript),
  const ScriptEntry(kPeerRevokeScript),
]);

/// Reject ambiguous identities before any override can be selected.
Map<String, String> indexScriptIds(Iterable<ScriptEntry> entries) {
  final ids = <String>{};
  final byPath = <String, String>{};
  for (final entry in entries) {
    if (!ids.add(entry.id) || byPath.containsKey(entry.path)) {
      throw StateError('Ambiguous script catalog');
    }
    byPath[entry.path] = entry.id;
  }
  return Map.unmodifiable(byPath);
}

/// Current upload path to stable storage ID, in editor order.
final Map<String, String> scriptIdsByPath = indexScriptIds(editableScripts);

/// Whether [relativePath] is a peer script loaded via [PeerScriptSource]
/// rather than the installer asset bundle.
bool isPeerScriptPath(String relativePath) => relativePath.startsWith('peers/');

/// Maps a peer relative path to the full asset path used by
/// [PeerScriptSource]; returns `null` for non-peer paths.
String? peerAssetPathFor(String relativePath) {
  switch (relativePath) {
    case kPeerAddScript:
      return PeerScriptSource.addAssetPath;
    case kPeerRevokeScript:
      return PeerScriptSource.revokeAssetPath;
    default:
      return null;
  }
}

/// Display group of a script, used to organise the editor's file picker.
enum ScriptGroup {
  /// The orchestrator, shared library and numbered installer modules.
  installer,

  /// The standalone hardening / anti-lockout scripts.
  hardening,

  /// The peer-monitoring agent bundle.
  monitoring,

  /// The peer add/revoke scripts.
  peers,

  /// Manual removal and failed-install rollback.
  recovery,
}

/// Classifies [relativePath] into its [ScriptGroup] for the picker.
ScriptGroup scriptGroupFor(String relativePath) {
  if (isPeerScriptPath(relativePath)) {
    return ScriptGroup.peers;
  }
  if (kTeardownBundleAssets.contains(relativePath)) {
    return ScriptGroup.recovery;
  }
  if (relativePath == kAntiLockoutScript ||
      relativePath == kDisablePasswordAuthScript) {
    return ScriptGroup.hardening;
  }
  if (kMonitorBundleAssets.contains(relativePath)) {
    return ScriptGroup.monitoring;
  }
  return ScriptGroup.installer;
}
