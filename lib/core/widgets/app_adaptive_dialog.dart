import 'package:fav/core/theme/app_dimens.dart';
import 'package:material_ui/material_ui.dart';

/// Full-screen on a phone, bounded on wider windows. The [body] must supply
/// its own scrolling so long or lazy lists never need intrinsic measurement.
class AppAdaptiveDialog extends StatelessWidget {
  /// Builds a task surface with independently reachable [actions].
  const AppAdaptiveDialog({
    required this.body,
    required this.actions,
    super.key,
  });

  /// A scrollable body including the task title.
  final Widget body;

  /// Actions remain visible while reviewing the content. The footer itself
  /// scrolls when a keyboard or large text leaves little vertical space.
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fullScreen =
        MediaQuery.sizeOf(context).shortestSide < AppSizes.dialogMaxWidth;
    final content = SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              fit: fullScreen ? FlexFit.tight : FlexFit.loose,
              child: body,
            ),
            if (actions.isNotEmpty)
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: constraints.maxHeight * .45,
                ),
                child: SingleChildScrollView(
                  primary: false,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                    vertical: AppSpacing.sm,
                  ),
                  child: OverflowBar(
                    alignment: MainAxisAlignment.end,
                    overflowAlignment: OverflowBarAlignment.end,
                    spacing: AppSpacing.sm,
                    overflowSpacing: AppSpacing.xs,
                    children: actions,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    final background = theme.scaffoldBackgroundColor;
    if (fullScreen) {
      return Dialog.fullscreen(backgroundColor: background, child: content);
    }
    return Dialog(
      backgroundColor: background,
      clipBehavior: Clip.antiAlias,
      constraints: const BoxConstraints(maxWidth: AppSizes.dialogMaxWidth),
      child: content,
    );
  }
}
