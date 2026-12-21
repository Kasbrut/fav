import 'package:fav/core/theme/app_dimens.dart';
import 'package:fav/core/widgets/app_group.dart';
import 'package:fav/core/widgets/app_search_field.dart';
import 'package:fav/core/widgets/responsive_content.dart';
import 'package:fav/features/help/presentation/widgets/help_category_tile.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Localized entry indexed in the hub and in its own category.
class HelpEntry {
  /// [description] is indexed even in compact lists.
  const HelpEntry(
    this.path,
    this.icon,
    this.title, {
    this.subtitle,
    this.description = '',
  });

  /// In-app route, never taken from the query.
  final String path;

  /// Leading icon.
  final IconData icon;

  /// Destination title.
  final String title;

  /// Optional secondary line.
  final String? subtitle;

  /// Additional content such as a definition.
  final String description;

  /// Accept spaces in place of error-code separators.
  bool matches(String query) => _normalize(
    '$title $description ${subtitle ?? ''}',
  ).contains(_normalize(query));

  static String _normalize(String s) =>
      s.toLowerCase().replaceAll(RegExp('[-_ ]+'), ' ');

  /// Shared appearance of results and shortcuts.
  Widget tile(BuildContext context, {bool featured = false}) =>
      HelpCategoryTile(
        title: title,
        icon: icon,
        subtitle: subtitle,
        featured: featured,
        onTap: () => context.push(path),
      );
}

/// Searchable help content with a dedicated empty state and scroll reset.
class HelpSearch extends StatefulWidget {
  /// Shows [landing] for an empty query, or the complete index by default.
  const HelpSearch({required this.entries, this.landing, this.hint, super.key});

  /// Restricts the search prompt to the active category.
  final String? hint;

  /// Indexed destinations, in display order.
  final List<HelpEntry> entries;

  /// Optional hub page below the search field.
  final Widget? landing;

  @override
  State<HelpSearch> createState() => _HelpSearchState();
}

class _HelpSearchState extends State<HelpSearch> {
  String _query = '';
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final hits = widget.entries.where((e) => e.matches(_query)).toList();
    return ResponsiveContent(
      child: ListView(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(18, 12, 18, AppSpacing.xxl),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          AppSearchField(
            hintText: widget.hint ?? t.helpSearchHint,
            onChanged: (value) {
              if (_scroll.hasClients) _scroll.jumpTo(0);
              setState(() => _query = value.trim());
            },
          ),
          const SizedBox(height: AppSpacing.lg),
          if (_query.isEmpty && widget.landing != null)
            widget.landing!
          else if (hits.isEmpty)
            Semantics(liveRegion: true, child: Text(t.helpNoMatches))
          else
            AppGroup(children: [for (final hit in hits) hit.tile(context)]),
        ],
      ),
    );
  }
}
