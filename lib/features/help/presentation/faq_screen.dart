import 'package:fav/features/help/presentation/widgets/help_markdown_screen.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// FAQ screen — renders `faq.<locale>.md` from the bundled
/// `lib/assets/help/faq/` directory. External links go through a
/// confirmation dialog; `glossary://` links navigate inside Help.
class FaqScreen extends StatelessWidget {
  /// Creates the screen.
  const FaqScreen({this.section = -1, super.key});

  /// Optional section selected from search.
  final int section;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return HelpMarkdownScreen(
      faq: true,
      section: section,
      title: l10n.helpFaqTitle,
      assetStem: 'faq/faq',
    );
  }
}
