import 'package:fav/core/theme/app_dimens.dart';
import 'package:fav/core/widgets/app_group.dart';
import 'package:fav/core/widgets/app_page_body.dart';
import 'package:fav/core/widgets/app_search_field.dart';
import 'package:fav/core/widgets/empty_state.dart';
import 'package:fav/core/widgets/primary_button.dart';
import 'package:fav/core/widgets/responsive_app_bar.dart';
import 'package:fav/core/widgets/responsive_content.dart';
import 'package:fav/core/widgets/secondary_button.dart';
import 'package:fav/features/help/presentation/external_link.dart';
import 'package:fav/features/help/presentation/help_articles.dart';
import 'package:fav/features/help/presentation/widgets/help_markdown_view.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Scaffold shared by the static Help pages (FAQ, getting started,
/// firewall guide, resources, donate): renders
/// `lib/assets/help/<assetStem>.<locale>.md` with a fallback to the English
/// file, caches the load per locale — the old per-screen FutureBuilders
/// re-read the asset on every rebuild — and shows a retryable error view
/// instead of an endless spinner when both loads fail (deep-audit low nit).
class HelpMarkdownScreen extends StatefulWidget {
  /// Creates the screen.
  const HelpMarkdownScreen({
    required this.title,
    required this.assetStem,
    super.key,
    this.loadAsset,
    this.section = 0,
    this.guide = false,
    this.faq = false,
  });

  /// Section index from the help search.
  final int section;

  /// Use the five-step layout for the getting started guide.
  final bool guide;

  /// Show searchable expandable answers.
  final bool faq;

  /// AppBar title.
  final String title;

  /// Directory + basename under `lib/assets/help/`, e.g. `faq/faq` →
  /// `lib/assets/help/faq/faq.<locale>.md`.
  final String assetStem;

  /// Asset loader, injectable for tests; defaults to the bundled assets.
  final Future<String> Function(String path)? loadAsset;

  @override
  State<HelpMarkdownScreen> createState() => _HelpMarkdownScreenState();
}

class _HelpMarkdownScreenState extends State<HelpMarkdownScreen> {
  Future<String>? _markdown;
  String? _locale;

  late int _step = widget.section.clamp(0, 4);
  String _query = '';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // One load per locale: re-resolve only when the app language changes.
    final locale = Localizations.localeOf(context).languageCode;
    if (locale != _locale) {
      _locale = locale;
      _markdown = _loadFor(locale);
    }
  }

  Future<String> _loadFor(String locale) =>
      loadArticle(widget.assetStem, locale, loadAsset: widget.loadAsset);

  Widget _article(String data) => HelpMarkdownView(
    data: data,
    onGlossary: (slug) => context.push('/help/glossary/$slug'),
    onErrorCode: (code) => context.push('/help/errors/$code'),
    onExternal: (uri) => confirmAndLaunchExternal(context, uri),
  );

  Widget _guide(List<({String title, String body})> parts) {
    final t = AppLocalizations.of(context)!;
    final text = Theme.of(context).textTheme;
    final item = parts[_step];
    final last = _step == 4;
    return AppPageBody(
      key: ValueKey(_step),
      action: PrimaryButton(
        label: last ? t.actionDone : t.actionContinue,
        icon: last ? Icons.check : Icons.arrow_forward,
        onPressed: () {
          if (!last) {
            setState(() => _step++);
            return;
          }
          if (context.canPop()) {
            context.pop();
          } else {
            context.go('/help');
          }
        },
      ),
      secondaryAction: _step == 0
          ? null
          : SecondaryButton(
              label: MaterialLocalizations.of(context).backButtonTooltip,
              onPressed: () => setState(() => _step--),
            ),
      children: [
        Row(
          children: [
            for (var j = 0; j < 5; j++)
              Expanded(
                child: Tooltip(
                  message: parts[j].title,
                  child: InkWell(
                    onTap: () => setState(() => _step = j),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 3,
                        vertical: 21,
                      ),
                      child: LinearProgressIndicator(
                        borderRadius: BorderRadius.circular(AppRadii.badge),
                        value: _step >= j ? 1 : 0,
                        minHeight: 5,
                        color: Theme.of(context).colorScheme.primary,
                        backgroundColor: Theme.of(
                          context,
                        ).colorScheme.outlineVariant,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        Text(
          '${t.helpStepLabel} ${_step + 1} / 5',
          style: text.titleSmall?.copyWith(
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          item.title.replaceFirst(RegExp(r'^\d+\.\s*'), ''),
          style: text.headlineSmall,
        ),
        const SizedBox(height: AppSpacing.lg),
        _article(item.body),
        if (last)
          for (final extra in parts.skip(5)) ...[
            const SizedBox(height: AppSpacing.lg),
            Text(extra.title, style: text.titleLarge),
            const SizedBox(height: AppSpacing.sm),
            _article(extra.body),
          ],
      ],
    );
  }

  Widget _faq(List<({String title, String body})> parts) {
    final t = AppLocalizations.of(context)!;
    final selected = widget.section;
    final items = [
      if (selected >= 0 && selected < parts.length) selected,
      for (var i = 0; i < parts.length; i++)
        if (i != selected) i,
    ];
    final matches = items
        .where(
          (n) => '${parts[n].title} ${parts[n].body}'.toLowerCase().contains(
            _query,
          ),
        )
        .toList();
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        AppSearchField(
          hintText: t.helpFaqSearchHint,
          onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
        ),
        const SizedBox(height: AppSpacing.lg),
        if (matches.isEmpty)
          Text(t.helpNoMatches)
        else
          AppGroup(
            children: [
              for (final index in matches)
                ExpansionTile(
                  key: ValueKey(index),
                  initiallyExpanded: index == selected,
                  title: Text(parts[index].title),
                  expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
                  childrenPadding: const EdgeInsets.all(AppSpacing.lg),
                  children: [_article(parts[index].body)],
                ),
            ],
          ),
      ],
    );
  }

  void _retry() {
    // Block body on purpose: an arrow closure would RETURN the assigned
    // Future and trip setState's returned-a-Future assert.
    setState(() {
      _markdown = _loadFor(_locale!);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: ResponsiveAppBar(
        title: widget.title,
        maxContentWidth: AppSizes.contentMaxWidth,
      ),
      body: ResponsiveContent(
        child: FutureBuilder<String>(
          future: _markdown,
          builder: (context, snap) {
            if (snap.hasError) {
              return EmptyState(
                icon: Icons.menu_book_outlined,
                title: l10n.helpContentLoadError,
                action: TextButton(
                  onPressed: _retry,
                  child: Text(l10n.actionRetry),
                ),
              );
            }
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final parts = articleSections(snap.data!);
            if (widget.guide && parts.length >= 5) return _guide(parts);
            if (widget.faq && parts.isNotEmpty) return _faq(parts);
            return Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.xxl,
              ),
              child: SingleChildScrollView(child: _article(snap.data!)),
            );
          },
        ),
      ),
    );
  }
}
