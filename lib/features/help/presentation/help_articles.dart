import 'package:flutter/services.dart';

/// Loads the bundled article for the selected locale with English fallback.
Future<String> loadArticle(
  String stem,
  String locale, {
  Future<String> Function(String)? loadAsset,
}) async {
  final load = loadAsset ?? rootBundle.loadString;
  final base = 'lib/assets/help/$stem';
  try {
    return await load('$base.$locale.md');
  } on Object catch (_) {
    return await load('$base.en.md');
  }
}

/// Preserves Markdown sections, including links, lists and notices.
List<({String title, String body})> articleSections(String data) {
  final sections = data.split(RegExp('^## ', multiLine: true)).skip(1);
  return [
    for (final section in sections)
      if (section.contains('\n'))
        (
          title: section.split('\n').first.trim(),
          body: section.substring(section.indexOf('\n')).trim(),
        ),
  ];
}
