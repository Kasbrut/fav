import 'package:fav/core/router/app_router.dart';
import 'package:fav/core/widgets/app_group.dart';
import 'package:fav/features/settings/presentation/widgets/wipe_confirmation_dialogs.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Danger zone section on the Settings screen. Single destructive action.
class DangerZoneSection extends StatelessWidget {
  /// Creates the section.
  const DangerZoneSection({super.key});

  Future<void> _onWipe(BuildContext context) async {
    final confirmed = await WipeConfirmationFlow.show(context);
    if (!confirmed || !context.mounted) return;
    // `go` replaces the whole stack with the post-wipe screen BEFORE any box
    // closes, so no mounted screen is left watching a box-backed provider
    // while the wipe runs (audit M11). The screen itself performs the wipe
    // and shows its outcome. `extra: true` is the confirmation token the
    // route guard requires — without it the route bounces to the server
    // list, so a platform-injected `/post-wipe` cannot wipe (audit H1).
    context.go(postWipeRoute, extra: true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return AppGroup(
      children: [
        ListTile(
          leading: const Icon(Icons.delete_outline),
          iconColor: theme.colorScheme.error,
          textColor: theme.colorScheme.error,
          title: Text(l10n.settingsWipeButton),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _onWipe(context),
        ),
      ],
    );
  }
}
