import 'package:fav/core/theme/app_dimens.dart';
import 'package:fav/core/widgets/responsive_content.dart';
import 'package:material_ui/material_ui.dart';

/// A short form or summary with reachable actions. All fields stay mounted
/// for validation, including those outside the visible part of the form.
class AppPageBody extends StatelessWidget {
  /// Pins the actions when there is room, otherwise scrolls them with the page.
  const AppPageBody({
    required this.children,
    required this.action,
    this.secondaryAction,
    super.key,
  });

  /// Page content, in reading order.
  final List<Widget> children;

  /// The main action at the end of the page.
  final Widget action;

  /// An optional alternative, placed before the main action.
  final Widget? secondaryAction;

  /// Keep short feedback clear of the main action on standard phone layouts.
  /// A small landscape window needs the full height for the message instead.
  static SnackBar feedback(BuildContext context, String message) {
    final height =
        MediaQuery.sizeOf(context).height -
        MediaQuery.viewInsetsOf(context).bottom;
    final unit = MediaQuery.textScalerOf(context).scale(16);
    return SnackBar(
      behavior: SnackBarBehavior.floating,
      margin: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        height > unit * 24 ? AppSizes.minTouchTarget + unit * 2 : AppSpacing.md,
      ),
      content: Text(message),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textSize = MediaQuery.textScalerOf(context).scale(16);
    return SafeArea(
      child: ResponsiveContent(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final stack = constraints.maxWidth < textSize * 21;
            final inline = constraints.maxHeight < textSize * 17;
            final other = secondaryAction;
            final controls = other == null
                ? action
                : stack
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      other,
                      const SizedBox(height: AppSpacing.sm),
                      action,
                    ],
                  )
                : Row(
                    children: [
                      Expanded(child: other),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(child: action),
                    ],
                  );
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.md,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ...children,
                          if (inline) ...[
                            const SizedBox(height: AppSpacing.lg),
                            controls,
                          ],
                        ],
                      ),
                    ),
                  ),
                  if (!inline)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.sm,
                      ),
                      child: controls,
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
