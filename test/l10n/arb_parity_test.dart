import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Enforces that all shipped locales carry exactly the English key set.
///
/// `gen-l10n` silently falls back on a missing key, so a locale gap is
/// invisible at runtime; this test locks in the 10-locale parity CONTRIBUTING
/// require (previously only en/it were checked, for subsets).
void main() {
  const locales = ['en', 'it', 'de', 'es', 'fr', 'pt', 'ru', 'tr', 'uk', 'zh'];

  Set<String> messageKeys(String locale) {
    final raw = File('lib/l10n/app_$locale.arb').readAsStringSync();
    final json = jsonDecode(raw) as Map<String, dynamic>;
    // Skip @@metadata (@@locale, …) and @-prefixed per-key metadata entries.
    return json.keys.where((k) => !k.startsWith('@')).toSet();
  }

  String message(String locale, String key) {
    final raw = File('lib/l10n/app_$locale.arb').readAsStringSync();
    return (jsonDecode(raw) as Map<String, dynamic>)[key] as String;
  }

  test('every shipped locale has exactly the English message key set', () {
    final en = messageKeys('en');
    expect(en, isNotEmpty);
    for (final locale in locales.where((l) => l != 'en')) {
      final keys = messageKeys(locale);
      expect(
        keys.difference(en),
        isEmpty,
        reason: 'app_$locale.arb has keys not in app_en.arb',
      );
      expect(
        en.difference(keys),
        isEmpty,
        reason: 'app_$locale.arb is missing keys present in app_en.arb',
      );
    }
  });

  test('translations keep message arguments and localize long prose', () {
    Map<String, String> messages(String locale) {
      final raw = File('lib/l10n/app_$locale.arb').readAsStringSync();
      final data = jsonDecode(raw) as Map<String, dynamic>;
      return {
        for (final entry in data.entries)
          if (!entry.key.startsWith('@')) entry.key: entry.value as String,
      };
    }

    // Some languages repeat an argument in multiple plural branches.
    final argument = RegExp(r'\{(\w+)(?=,|\})');
    Set<String> arguments(String value) =>
        argument.allMatches(value).map((m) => m[1]!).toSet();

    final english = messages('en');
    for (final locale in locales.where((l) => l != 'en')) {
      for (final entry in messages(locale).entries) {
        final key = entry.key;
        final message = entry.value;
        final original = english[key]!;
        final id = '$locale.$key';
        expect(message.trim(), isNotEmpty, reason: id);
        expect(arguments(message), arguments(original), reason: id);
        // Catch whole paragraphs copied from the template while allowing
        // short labels, technical examples and the application's full name.
        if (key != 'settingsFullName' && original.split(' ').length >= 8) {
          expect(message, isNot(original), reason: id);
        }
      }
    }
  });

  test('peer revocation confirmation word is localized and uppercase', () {
    const expected = {
      'en': 'REVOKE',
      'it': 'REVOCA',
      'de': 'WIDERRUFEN',
      'es': 'REVOCAR',
      'fr': 'RÉVOQUER',
      'pt': 'REVOGAR',
      'ru': 'ОТОЗВАТЬ',
      'tr': 'İPTAL ET',
      'uk': 'ВІДКЛИКАТИ',
      'zh': '撤销',
    };

    for (final entry in expected.entries) {
      final word = message(entry.key, 'backupRevokeWord');
      expect(word, entry.value, reason: 'Unexpected ${entry.key} word');
      expect(word, word.toUpperCase(), reason: '${entry.key} is not uppercase');
    }
  });
}
