import 'package:fav/core/theme/app_dimens.dart';
import 'package:material_ui/material_ui.dart';

/// Shared content for primary and secondary actions. The enclosing button
/// controls its own style and whether it accepts input.
class ActionButtonContent extends StatelessWidget {
  /// Displays the label and optional icon, or a named progress indicator.
  const ActionButtonContent({
    required this.label,
    required this.icon,
    required this.progressColor,
    super.key,
  });

  /// Accessible action name, including while the indicator is visible.
  final String label;

  /// Optional leading icon.
  final IconData? icon;

  /// Indicator color during loading, or null to display the action.
  final Color? progressColor;

  @override
  Widget build(BuildContext context) {
    if (progressColor case final color?) {
      return SizedBox.square(
        dimension: AppSpacing.lg,
        child: CircularProgressIndicator(
          semanticsLabel: label,
          strokeWidth: 2,
          valueColor: AlwaysStoppedAnimation(color),
        ),
      );
    }
    final text = Text(label, textAlign: TextAlign.center);
    if (icon == null) return text;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18),
        const SizedBox(width: AppSpacing.sm),
        Flexible(child: text),
      ],
    );
  }
}
