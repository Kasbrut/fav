import 'package:fav/core/widgets/action_button_content.dart';
import 'package:material_ui/material_ui.dart';

/// A full-width, high-emphasis primary action button.
///
/// When [isLoading] is true the button shows a spinner and is disabled.
class PrimaryButton extends StatelessWidget {
  /// Creates a [PrimaryButton] labelled [label].
  const PrimaryButton({
    required this.label,
    this.onPressed,
    this.icon,
    this.isLoading = false,
    super.key,
  });

  /// The button label.
  final String label;

  /// Called when the button is pressed; null disables the button.
  final VoidCallback? onPressed;

  /// Optional leading icon.
  final IconData? icon;

  /// Whether to show a loading spinner instead of the label.
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        onPressed: isLoading ? null : onPressed,
        child: ActionButtonContent(
          label: label,
          icon: icon,
          progressColor: isLoading
              ? Theme.of(context).colorScheme.onPrimary
              : null,
        ),
      ),
    );
  }
}
