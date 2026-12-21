import 'package:fav/core/theme/app_dimens.dart';
import 'package:fav/core/widgets/responsive_app_bar.dart';
import 'package:fav/core/widgets/responsive_content.dart';
import 'package:fav/features/help/presentation/help_index.dart';
import 'package:fav/features/help/presentation/widgets/help_search.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// A searchable index or a single definition for an internal glossary link.
class GlossaryScreen extends StatelessWidget {
  /// Unknown slugs fall back to the full index.
  const GlossaryScreen({this.term, super.key});

  /// Stable slug, independent of language.
  final String? term;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final entries = glossaryIndex(t);
    final entry = entries
        .where((e) => e.path == '/help/glossary/$term')
        .firstOrNull;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: ResponsiveAppBar(
        title: t.helpGlossaryTitle,
        maxContentWidth: AppSizes.contentMaxWidth,
      ),
      body: entry == null
          ? HelpSearch(entries: entries, hint: t.helpGlossarySearchHint)
          : ResponsiveContent(
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.xl),
                children: [
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Icon(entry.icon, color: theme.colorScheme.primary),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text(entry.title, style: theme.textTheme.headlineSmall),
                  const SizedBox(height: AppSpacing.md),
                  SelectableText(
                    entry.description,
                    style: theme.textTheme.bodyLarge,
                  ),
                ],
              ),
            ),
    );
  }
}
