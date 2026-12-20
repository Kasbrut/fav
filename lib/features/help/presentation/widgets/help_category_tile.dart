import 'package:fav/core/theme/app_dimens.dart';
import 'package:fav/core/widgets/app_card.dart';
import 'package:material_ui/material_ui.dart';

/// A help destination that can also be presented as a featured tile.
class HelpCategoryTile extends StatelessWidget {
  /// Creates a destination using localized labels.
  const HelpCategoryTile({
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.featured = false,
    super.key,
  });

  /// Leading symbol.
  final IconData icon;

  /// Accessible title.
  final String title;

  /// Supporting detail when needed.
  final String? subtitle;

  /// Whether this appears as a prominent shortcut.
  final bool featured;

  /// Opens the destination.
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (featured) {
      return AppCard(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: theme.colorScheme.primary, size: 26),
            const SizedBox(height: AppSpacing.md),
            Text(title, style: theme.textTheme.titleMedium),
          ],
        ),
      );
    }
    return ListTile(
      leading: Icon(icon, size: 22, color: theme.colorScheme.primary),
      title: Text(title),
      subtitle: subtitle == null ? null : Text(subtitle!),
      trailing: Icon(
        Icons.chevron_right,
        color: theme.colorScheme.onSurfaceVariant,
        size: 20,
      ),
      onTap: onTap,
    );
  }
}
