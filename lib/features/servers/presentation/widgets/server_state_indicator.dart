import 'package:fav/core/theme/app_dimens.dart';
import 'package:fav/core/theme/app_semantic_colors.dart';
import 'package:fav/features/servers/domain/server.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Persistent configuration, distinct from reachability and live peer counts.
class ServerStateIndicator extends StatelessWidget {
  /// Creates an indicator for [server].
  const ServerStateIndicator({
    required this.server,
    this.foreground,
    super.key,
  });

  /// Server whose configuration state is represented.
  final Server server;

  /// Override for a fixed-contrast illustrated background.
  final Color? foreground;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final (
      label,
      icon,
      color,
    ) = switch (server.installation?.hardeningApplied) {
      null => (
        t.statusNotInstalled,
        Icons.dns_outlined,
        theme.colorScheme.onSurfaceVariant,
      ),
      false => (
        t.statusWireguardInstalled,
        Icons.shield_outlined,
        context.semantic.info,
      ),
      true => (
        'WireGuard · ${t.statusHardened}',
        Icons.verified_user_outlined,
        context.semantic.success,
      ),
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18, color: foreground ?? color),
        const SizedBox(width: AppSpacing.xs),
        Flexible(
          child: Text(
            label,
            style: theme.textTheme.titleSmall?.copyWith(
              color: foreground ?? color,
            ),
          ),
        ),
      ],
    );
  }
}
