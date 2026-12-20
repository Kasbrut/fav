import 'package:fav/core/theme/app_dimens.dart';
import 'package:fav/core/widgets/app_group.dart';
import 'package:fav/core/widgets/responsive_app_bar.dart';
import 'package:fav/core/widgets/section_header.dart';
import 'package:fav/features/help/presentation/help_articles.dart';
import 'package:fav/features/help/presentation/help_index.dart';
import 'package:fav/features/help/presentation/widgets/help_featured_card.dart';
import 'package:fav/features/help/presentation/widgets/help_search.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Help landing page with a local search across categories and articles.
class HelpHubScreen extends StatefulWidget {
  /// Creates the hub.
  const HelpHubScreen({super.key});

  @override
  State<HelpHubScreen> createState() => _HelpHubScreenState();
}

class _HelpHubScreenState extends State<HelpHubScreen> {
  String? _locale;
  late Future<List<HelpEntry>> _articles;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final language = Localizations.localeOf(context).languageCode;
    if (language != _locale) {
      _locale = language;
      _articles = _indexArticles(language);
    }
  }

  Future<List<HelpEntry>> _indexArticles(String language) async {
    final results = <HelpEntry>[];
    for (final (stem, path, icon) in [
      ('faq', 'faq', Icons.help_outline),
      ('getting_started', 'getting-started', Icons.menu_book_outlined),
    ]) {
      try {
        final data = await loadArticle('$stem/$stem', language);
        for (final (n, article) in articleSections(data).indexed) {
          results.add(
            HelpEntry(
              '/help/$path?section=$n',
              icon,
              article.title,
              description: article.body,
            ),
          );
        }
      } on Object catch (_) {
        // Keep the category link so the reader can show its retry action.
      }
    }
    return results;
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final start = HelpEntry(
      '/help/getting-started',
      Icons.menu_book_outlined,
      t.helpHubQuickStartTitle,
      description: t.helpHubQuickStartBody,
    );
    final glossary = HelpEntry(
      '/help/glossary',
      Icons.menu_book_outlined,
      t.helpHubGlossary,
      description: t.helpHubGlossarySubtitle,
    );
    final errors = HelpEntry(
      '/help/errors',
      Icons.error_outline,
      t.helpHubErrors,
      description: t.helpHubErrorsSubtitle,
    );
    final guides = [
      HelpEntry(
        '/help/faq',
        Icons.help_outline,
        t.helpHubFaq,
        description: t.helpHubFaqSubtitle,
      ),
      HelpEntry(
        '/help/firewall',
        Icons.shield_outlined,
        t.helpHubFirewall,
        description: t.helpHubFirewallSubtitle,
      ),
      HelpEntry(
        '/help/resources',
        Icons.link,
        t.helpHubResources,
        description: t.helpHubResourcesSubtitle,
      ),
    ];
    final report = HelpEntry(
      '/help/report-issue',
      Icons.bug_report_outlined,
      t.helpHubReportIssue,
      description: t.helpHubReportIssueSubtitle,
    );
    final donate = HelpEntry(
      '/help/donate',
      Icons.favorite_border,
      t.helpHubDonate,
      description: t.helpHubDonateSubtitle,
    );
    final index = [
      start,
      errors,
      glossary,
      ...guides,
      report,
      donate,
      ...glossaryIndex(t),
      ...errorIndex(t),
    ];
    final landing = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        HelpFeaturedCard(
          title: start.title,
          body: t.helpQuickGuide,
          ctaLabel: t.helpHubQuickStartCta,
          onTap: () => context.push(start.path),
        ),
        const SizedBox(height: AppSpacing.md),
        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth <
                MediaQuery.textScalerOf(context).scale(296)) {
              return AppGroup(
                children: [errors.tile(context), glossary.tile(context)],
              );
            }
            return IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: errors.tile(context, featured: true)),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(child: glossary.tile(context, featured: true)),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: AppSpacing.md),
        AppGroup(children: [for (final entry in guides) entry.tile(context)]),
        const SizedBox(height: AppSpacing.lg),
        SectionHeader(label: t.helpParticipate),
        const SizedBox(height: AppSpacing.sm),
        AppGroup(children: [report.tile(context), donate.tile(context)]),
      ],
    );
    return Scaffold(
      appBar: ResponsiveAppBar(
        title: t.helpTitle,
        landing: true,
        maxContentWidth: AppSizes.contentMaxWidth,
        actions: [
          IconButton(
            tooltip: report.title,
            onPressed: () => context.push(report.path),
            icon: const Icon(Icons.mail_outline),
          ),
        ],
      ),
      body: FutureBuilder<List<HelpEntry>>(
        future: _articles,
        builder: (context, snapshot) => HelpSearch(
          entries: [...index, ...?snapshot.data],
          landing: landing,
        ),
      ),
    );
  }
}
