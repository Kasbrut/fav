import 'dart:io';

import 'package:fav/core/errors/app_exception.dart';
import 'package:fav/features/help/domain/glossary_entries.dart';
import 'package:fav/features/help/presentation/help_articles.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const topics = {'donate', 'faq', 'firewall', 'getting_started', 'resources'};
  final targets = {
    for (final term in glossaryEntries) 'glossary://${term.slug}',
    for (final error in ErrorCode.values) 'help-error://${error.id}',
  };
  final links = RegExp(r'\]\(([^)]+)\)');
  String article(String topic, String language) =>
      File('lib/assets/help/$topic/$topic.$language.md').readAsStringSync();

  // Search results link to section numbers, so a missing translation can
  // otherwise open a different question after a language change.
  final faqCount = articleSections(article('faq', 'en')).length;
  for (final locale in AppLocalizations.supportedLocales) {
    final language = locale.languageCode;
    test('complete help and valid internal links for $language', () {
      for (final topic in topics) {
        final data = article(topic, language);
        final id = '$topic.$language';
        expect(data.trim(), startsWith('# '), reason: id);
        final sections = articleSections(data);
        if (topic == 'faq') {
          expect(sections, hasLength(faqCount), reason: id);
          expect(
            sections.map((s) => s.title).toSet(),
            hasLength(faqCount),
            reason: id,
          );
        }
        if (topic == 'getting_started') {
          // Five interactive steps, with IPv6 guidance below the final step.
          expect(sections, hasLength(6), reason: id);
          expect(sections.last.body, contains('IPv6'), reason: id);
        }
        for (final part in sections) {
          expect(part.title, isNotEmpty, reason: id);
          expect(part.body, isNotEmpty, reason: '$id ${part.title}');
        }
        for (final match in links.allMatches(data)) {
          final href = match[1]!;
          final uri = Uri.parse(href);
          if (uri.scheme == 'https') {
            expect(uri.host, isNotEmpty, reason: id);
          } else {
            expect(targets, contains(href), reason: id);
          }
        }
      }
    });
  }
}
