import 'package:fav/core/theme/app_dimens.dart';
import 'package:material_ui/material_ui.dart';

/// Shared fixed-contrast backdrop for the illustrated and compact headers.
class AppHeroSurface extends StatelessWidget {
  /// Creates a tinted surface that can also host an ink response.
  const AppHeroSurface({required this.child, this.onTap, super.key});

  /// Contents drawn above the gradient.
  final Widget child;

  /// Optional whole-surface interaction.
  final VoidCallback? onTap;

  /// Secondary text on the violet surface, independent of system brightness.
  static const muted = Color(0xFFDED8F6);

  /// Foreground for text and icons on the violet surface.
  static const Color foreground = Colors.white;

  @override
  Widget build(BuildContext context) => Material(
    borderRadius: BorderRadius.circular(AppRadii.large),
    clipBehavior: Clip.antiAlias,
    color: const Color(0xFF241E40),
    child: Ink(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(.78, -.55),
          radius: 1.65,
          colors: [Color(0xFF55408D), Color(0xFF382B61), Color(0xFF241E40)],
        ),
      ),
      child: IconTheme.merge(
        data: const IconThemeData(color: foreground),
        child: DefaultTextStyle.merge(
          style: const TextStyle(color: foreground),
          child: onTap == null ? child : InkWell(onTap: onTap, child: child),
        ),
      ),
    ),
  );
}

/// Compact identity or status summary for a task page.
class AppFeatureHeader extends StatelessWidget {
  /// Combines an icon, a title and optional supporting text.
  const AppFeatureHeader({
    required this.icon,
    required this.title,
    this.subtitle,
    super.key,
  });

  /// Decorative mark for the task.
  final IconData icon;

  /// Primary information, allowed to wrap.
  final String title;

  /// Supporting text, such as a host name or installation status.
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AppHeroSurface(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact =
                constraints.maxWidth < 220 ||
                MediaQuery.textScalerOf(context).scale(16) > 25;
            return Row(
              children: [
                if (!compact) ...[
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .09),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: .16),
                      ),
                      borderRadius: BorderRadius.circular(AppRadii.control),
                    ),
                    child: Icon(icon, color: AppHeroSurface.muted, size: 27),
                  ),
                  const SizedBox(width: AppSpacing.lg),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: text.titleLarge?.copyWith(
                          color: AppHeroSurface.foreground,
                        ),
                      ),
                      if (subtitle case final value?) ...[
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          value,
                          style: text.bodyMedium?.copyWith(
                            color: AppHeroSurface.muted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
