import 'package:fav/core/theme/app_dimens.dart';
import 'package:material_ui/material_ui.dart';

/// Keeps backup actions in view unless the keyboard or text scale makes the
/// viewport too short. In that case the actions scroll with the form.
class BackupDialog extends StatelessWidget {
  /// Creates a backup step, optionally filling a compact display for review.
  const BackupDialog({
    required this.title,
    required this.content,
    required this.actions,
    this.review = false,
    super.key,
  });

  /// Heading announced when entering the step.
  final String title;

  /// Scrollable form content.
  final Widget content;

  /// Actions displayed in reading order.
  final List<Widget> actions;

  /// Whether this is the long review step.
  final bool review;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final size = MediaQuery.sizeOf(context);
    final fullscreen = review && size.shortestSide < 600;
    final padding = size.width < 600 ? AppSpacing.lg : AppSpacing.xl;
    final footer = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Divider(),
        Padding(
          padding: EdgeInsets.symmetric(
            horizontal: padding,
            vertical: AppSpacing.md,
          ),
          child: OverflowBar(
            alignment: MainAxisAlignment.end,
            overflowAlignment: OverflowBarAlignment.end,
            spacing: AppSpacing.sm,
            overflowSpacing: AppSpacing.sm,
            children: actions,
          ),
        ),
      ],
    );
    final body = LayoutBuilder(
      builder: (context, constraints) {
        final pinActions =
            constraints.maxHeight >= 400 &&
            MediaQuery.textScalerOf(context).scale(14) <= 21;
        return Column(
          mainAxisSize: fullscreen ? MainAxisSize.max : MainAxisSize.min,
          children: [
            Flexible(
              fit: fullscreen ? FlexFit.tight : FlexFit.loose,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: EdgeInsets.all(padding),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Semantics(
                            header: true,
                            namesRoute: true,
                            child: Text(
                              title,
                              style: theme.textTheme.titleLarge,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          content,
                        ],
                      ),
                    ),
                    if (!pinActions) footer,
                  ],
                ),
              ),
            ),
            if (pinActions) footer,
          ],
        );
      },
    );
    if (fullscreen) {
      return Dialog.fullscreen(
        backgroundColor: theme.scaffoldBackgroundColor,
        child: SafeArea(child: body),
      );
    }
    return Dialog(
      backgroundColor: review ? theme.scaffoldBackgroundColor : null,
      insetPadding: const EdgeInsets.all(AppSpacing.lg),
      constraints: const BoxConstraints(maxWidth: AppSizes.dialogMaxWidth),
      child: body,
    );
  }
}
