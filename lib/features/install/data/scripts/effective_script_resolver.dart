import 'dart:convert';
import 'dart:typed_data';

import 'package:fav/core/errors/app_exception.dart';
import 'package:fav/features/install/data/scripts/asset_script_repository.dart';
import 'package:fav/features/install/data/scripts/editable_script_catalog.dart';
import 'package:fav/features/install/data/scripts/hive_user_script_repository.dart';
import 'package:fav/features/install/data/scripts/script_integrity.dart';
import 'package:fav/features/install/domain/installer_release.dart';
import 'package:fav/features/install/domain/script_source.dart';
import 'package:fav/features/install/domain/user_script_repository.dart';
import 'package:fav/features/peers/data/peer_script_source.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Resolves the *effective* content of every script: the user's editable
/// override when one exists, otherwise the immutable bundled original.
///
/// Overrides are stored in the encrypted `scripts` box keyed by stable ID
/// (see [scriptIdsByPath]) and are layered AFTER boot integrity
/// verification — the `bundle` passed here is the pristine, verified set, so a
/// tampered override can never corrupt the trusted baseline used for diff and
/// restore (spec §8.6).
class EffectiveScriptResolver {
  /// Creates a resolver over the verified `bundle`, the [_peerSource] (for the
  /// peer scripts that live outside the bundle) and the override [_overrides].
  EffectiveScriptResolver({
    required this._bundle,
    required this._peerSource,
    required this._overrides,
  });

  final ScriptBundle _bundle;
  final PeerScriptSource _peerSource;
  final UserScriptRepository _overrides;

  /// The pristine, integrity-verified installer bundle (no overrides applied).
  ScriptBundle get pristineBundle => _bundle;

  /// Returns the immutable original (bundled) bytes for [relativePath].
  ///
  /// Peer paths are sourced from [PeerScriptSource]; every other path from the
  /// verified installer `bundle`. Throws [AppException] (`scriptInvalid`) for a
  /// path that is neither.
  Future<Uint8List> originalBytesFor(String relativePath) async {
    if (isPeerScriptPath(relativePath)) {
      final scripts = await _peerSource.load();
      switch (relativePath) {
        case kPeerAddScript:
          return scripts.add.bytes;
        case kPeerRevokeScript:
          return scripts.revoke.bytes;
      }
    }
    final originalPath = scriptCandidates(relativePath).last;
    for (final asset in _bundle.assets) {
      if (asset.relativePath == originalPath) {
        return asset.bytes;
      }
    }
    throw const AppException(
      ErrorCode.scriptInvalid,
      detail: 'unknown script path',
    );
  }

  /// Returns the effective bytes for [relativePath]: the override when present,
  /// otherwise [originalBytesFor].
  Future<Uint8List> bytesFor(String relativePath) async {
    final id = scriptIdsByPath[relativePath];
    if (id == null) {
      throw const AppException(
        ErrorCode.scriptInvalid,
        detail: 'unknown script path',
      );
    }
    final original = await originalBytesFor(relativePath);
    return await _overrideFor(relativePath, original) ?? original;
  }

  Future<Uint8List?> _overrideFor(String path, Uint8List original) async {
    if (path == kReopenSshScript) return null;
    for (final candidate in scriptCandidates(path)) {
      final id = scriptIdsByPath[candidate];
      if (id == null) continue;
      final bytes = await _checkedOverride(id, original);
      if (bytes != null) return bytes;
    }
    return null;
  }

  Future<Uint8List?> _checkedOverride(String id, Uint8List original) async {
    final script = await _overrides.getById(id);
    if (script == null) return null;
    if (script.needsReview(original)) {
      throw const AppException(ErrorCode.scriptReview);
    }
    return Uint8List.fromList(utf8.encode(script.content));
  }

  /// Check shared customizations before connecting a legacy server without
  /// metadata. Defer scoped modules until its actual release is known.
  Future<void> checkUnscopedOverrides() async {
    for (final asset in _bundle.assets) {
      if (!scopedModules.contains(asset.relativePath)) {
        await _overrideFor(asset.relativePath, asset.bytes);
      }
    }
  }

  /// Validate only scripts relevant to the bundle. Peer overrides are
  /// resolved separately. SSH recovery always uses the verified original.
  Future<ScriptBundle> effectiveBundle({InstallerTarget? target}) async {
    final assets = <ScriptAsset>[];
    var modified = false;
    for (final asset in _bundle.assets) {
      final path = asset.relativePath;
      final bytes = await _overrideFor(
        scriptForTarget(path, target),
        asset.bytes,
      );
      if (bytes == null) {
        assets.add(asset);
      } else {
        modified = true;
        assets.add(ScriptAsset(relativePath: path, bytes: bytes));
      }
    }
    if (!modified) return _bundle;
    assets.sort((a, b) => a.relativePath.compareTo(b.relativePath));
    return ScriptBundle(
      assets: assets,
      bundleHash: canonicalBundleHash(assets),
    );
  }

  /// Include pending reviews in the editor indicator without executing them.
  Future<bool> hasAnyOverride() async {
    for (final id in scriptIdsByPath.values) {
      if (await _overrides.getById(id) != null) return true;
    }
    return false;
  }
}

/// Provides an [EffectiveScriptResolver] over the integrity-verified bundle.
final FutureProvider<EffectiveScriptResolver> effectiveScriptResolverProvider =
    FutureProvider<EffectiveScriptResolver>((ref) async {
      final bundle = await ref.watch(bootIntegrityProvider.future);
      return EffectiveScriptResolver(
        bundle: bundle,
        peerSource: ref.watch(peerScriptSourceProvider),
        overrides: ref.watch(userScriptRepositoryProvider),
      );
    });
