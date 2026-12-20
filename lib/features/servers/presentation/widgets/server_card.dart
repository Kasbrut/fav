import 'package:fav/core/theme/app_dimens.dart';
import 'package:fav/core/widgets/app_card.dart';
import 'package:fav/features/servers/domain/server.dart';
import 'package:fav/features/servers/presentation/widgets/server_identity.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Actions offered by a [ServerCard]'s overflow menu.
enum _ServerCardAction { install, history, remove }

/// A card showing a registered server in the server list (spec §9.1).
class ServerCard extends StatelessWidget {
  /// Creates a [ServerCard] for [server].
  const ServerCard({
    required this.server,
    required this.onTap,
    this.onRemove,
    this.onInstall,
    this.onHistory,
    super.key,
  });

  /// The server to display.
  final Server server;

  /// Called when the card is tapped.
  final VoidCallback onTap;

  /// Called to remove the server. When provided, an overflow menu offers a
  /// visible, keyboard- and screen-reader-accessible alternative to the
  /// swipe-to-delete gesture.
  final VoidCallback? onRemove;

  /// Called to install WireGuard on the server. Provided only while nothing
  /// is installed yet (failed install, or registered without installing).
  final VoidCallback? onInstall;

  /// Quick access for installed servers, identical to the detail app bar.
  final VoidCallback? onHistory;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final danger = Theme.of(context).colorScheme.error;
    final hasActions = onHistory != null || onInstall != null;
    PopupMenuItem<_ServerCardAction> entry(
      _ServerCardAction action,
      IconData icon,
      String label,
    ) {
      final color = action == _ServerCardAction.remove ? danger : null;
      return PopupMenuItem<_ServerCardAction>(
        value: action,
        child: Row(
          children: [
            Icon(icon, color: color),
            const SizedBox(width: AppSpacing.sm),
            Flexible(
              child: Text(label, style: TextStyle(color: color)),
            ),
          ],
        ),
      );
    }

    return AppCard(
      onTap: onTap,
      child: ServerIdentity(
        server: server,
        trailing: !hasActions && onRemove == null
            ? null
            : PopupMenuButton<_ServerCardAction>(
                icon: const Icon(Icons.more_vert),
                onSelected: (action) => switch (action) {
                  _ServerCardAction.install => onInstall!(),
                  _ServerCardAction.history => onHistory!(),
                  _ServerCardAction.remove => onRemove!(),
                },
                itemBuilder: (context) => [
                  if (onInstall != null)
                    entry(
                      _ServerCardAction.install,
                      Icons.download,
                      t.actionInstallWireguard,
                    ),
                  if (onHistory != null)
                    entry(
                      _ServerCardAction.history,
                      Icons.timeline,
                      t.historyOpenTooltip,
                    ),
                  if (hasActions && onRemove != null) const PopupMenuDivider(),
                  if (onRemove != null)
                    entry(
                      _ServerCardAction.remove,
                      Icons.delete_outline,
                      t.actionRemoveServer,
                    ),
                ],
              ),
      ),
    );
  }
}
