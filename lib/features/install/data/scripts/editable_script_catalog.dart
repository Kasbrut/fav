import 'package:fav/features/install/data/scripts/asset_script_repository.dart';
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

/// One source for the editor and all override lookups.
const List<ScriptEntry> editableScripts = [
  ...kInstallerEntries,
  ScriptEntry(kPeerAddScript),
  ScriptEntry(kPeerRevokeScript),
];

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
