import 'package:fav/core/widgets/action_button_content.dart';
import 'package:material_ui/material_ui.dart';

/// A full-width, medium-emphasis secondary action button.
class SecondaryButton extends StatelessWidget {
  /// Creates a [SecondaryButton] labelled [label].
  const SecondaryButton({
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

  /// Whether to show a loading spinner and disable the button.
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton(
        onPressed: isLoading ? null : onPressed,
        child: ActionButtonContent(
          label: label,
          icon: icon,
          progressColor: isLoading
              ? Theme.of(context).colorScheme.primary
              : null,
        ),
      ),
    );
  }
}
