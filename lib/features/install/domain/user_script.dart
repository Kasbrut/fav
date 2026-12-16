import 'dart:convert';

import 'package:fav/core/crypto/sha256_hasher.dart';
import 'package:meta/meta.dart';

/// A user-editable override of a bundled script, stored in the encrypted
/// database.
///
/// The stable [id] keeps the original path even after an asset moves.
/// The editor shows [contentHash] so users can verify a customization.
@immutable
class UserScript {
  /// Creates a [UserScript] with an already-computed [contentHash].
  ///
  /// Used when rebuilding from storage; for new versions prefer
  /// [UserScript.fromContent] so the hash cannot drift from the content.
  const UserScript({
    required this.id,
    required this.content,
    required this.contentHash,
    required this.createdAt,
    this.originalHash,
  });

  /// Creates a [UserScript] for [content], computing its SHA-256 hash.
  factory UserScript.fromContent({
    required String id,
    required String content,
    required DateTime createdAt,
    String? originalHash,
  }) {
    return UserScript(
      id: id,
      content: content,
      originalHash: originalHash,
      contentHash: sha256Hex(utf8.encode(content)),
      createdAt: createdAt,
    );
  }

  /// The overridden script's stable ID (e.g. `modules/60_firewall.sh`).
  final String id;

  /// The raw bash script content.
  final String content;

  /// Lowercase hexadecimal SHA-256 digest of [content].
  final String contentHash;

  /// Digest of the bundled bytes at last save, absent on legacy rows.
  final String? originalHash;

  /// Require review when either the baseline or saved content is uncertain.
  bool needsReview(List<int> original) =>
      originalHash != sha256Hex(original) ||
      contentHash != sha256Hex(utf8.encode(content));

  /// When this script version was saved.
  final DateTime createdAt;

  @override
  bool operator ==(Object other) {
    return other is UserScript &&
        other.id == id &&
        other.content == content &&
        other.contentHash == contentHash &&
        other.originalHash == originalHash &&
        other.createdAt == createdAt;
  }

  @override
  int get hashCode =>
      Object.hash(id, content, contentHash, originalHash, createdAt);
}
