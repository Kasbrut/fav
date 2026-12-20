import 'package:fav/core/router/app_router.dart';
import 'package:fav/features/profile/application/client_profile_provider.dart';
import 'package:fav/features/profile/presentation/widgets/profile_content.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Screen presenting the WireGuard client profile produced by an
/// installation (spec §9.1 `ProfileResult`, RF-16): QR code, parsed details,
/// the raw `.conf`, and Copy / Share / Save actions.
class ProfileResultScreen extends ConsumerWidget {
  /// Creates the [ProfileResultScreen] for the server identified by
  /// [serverId].
  const ProfileResultScreen({required this.serverId, super.key});

  /// Identifier of the server whose saved profile is shown.
  final String serverId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(
        // Reached either by `.push` from the server detail (back stack
        // available) or by `.go` from the install success screen (no back
        // stack — go_router cleared it on the route switch). Provide a
        // leading button that pops when it can and falls back to the
        // server detail otherwise, so iOS — which has no swipe-back here —
        // always has a visible way out.
        leading: IconButton(
          icon: const BackButtonIcon(),
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go(serverDetailPath(serverId));
            }
          },
        ),
        title: Text(l10n.profileTitle),
      ),
      body: ProfileContent(
        key: ValueKey(serverId),
        serverId: serverId,
        bundle: ref.watch(clientProfileProvider(serverId)),
      ),
    );
  }
}
