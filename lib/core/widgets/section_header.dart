import 'package:fav/core/theme/app_dimens.dart';
import 'package:material_ui/material_ui.dart';

/// A heading that preserves the capitalization of localized labels.
class SectionHeader extends StatelessWidget {
  /// Creates a [SectionHeader] with the given [label].
  const SectionHeader({required this.label, this.hint, super.key});

  /// The section title.
  final String label;

  /// Optional supporting line shown below the [label].
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          container: true,
          header: true,
          child: Text(
            label,
            style: theme.textTheme.titleMedium?.copyWith(
              fontSize: 19,
              letterSpacing: -.35,
            ),
          ),
        ),
        if (hint != null) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            hint!,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}
