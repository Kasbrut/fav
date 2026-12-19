import 'package:fav/core/theme/app_dimens.dart';
import 'package:material_ui/material_ui.dart';

/// Collapsible details using the app's flat styling and content spacing.
class ExpandableDetails extends StatelessWidget {
  /// Creates a collapsed group of related details.
  const ExpandableDetails({
    required this.title,
    required this.children,
    super.key,
  });

  /// Heading visible in both states.
  final String title;

  /// Content revealed when expanded.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: AppSpacing.sm),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        title: Text(title, style: theme.textTheme.titleSmall),
        children: children,
      ),
    );
  }
}
