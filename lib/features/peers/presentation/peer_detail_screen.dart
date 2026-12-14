import 'dart:async';
import 'package:fav/core/errors/app_exception.dart';
import 'package:fav/core/errors/error_messages.dart';
import 'package:fav/core/router/app_router.dart';
import 'package:fav/core/widgets/responsive_content.dart';
import 'package:fav/features/help/application/recent_errors_provider.dart';
import 'package:fav/features/help/presentation/error_help_link.dart';
import 'package:fav/features/peers/application/peer_secret_provider.dart';
import 'package:fav/features/peers/application/peers_controller.dart';
import 'package:fav/features/peers/domain/peer.dart';
import 'package:fav/features/peers/presentation/widgets/peer_rename_dialog.dart';
import 'package:fav/features/profile/presentation/widgets/profile_content.dart';
import 'package:fav/features/settings/application/preferences_controller.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Per-peer detail screen for the multi-peer v1.1 flow: QR, parsed details,
/// the raw `.conf`, Share/Copy/Save actions, and an inline rename for the
/// peer label.
class PeerDetailScreen extends ConsumerStatefulWidget {
  /// Creates a [PeerDetailScreen].
  const PeerDetailScreen({
    required this.serverId,
    required this.peerId,
    super.key,
  });

  /// Server this peer belongs to (drives the M15 live banner).
  final String serverId;

  /// Identifier of the peer to display.
  final String peerId;

  @override
  ConsumerState<PeerDetailScreen> createState() => _PeerDetailScreenState();
}

class _PeerDetailScreenState extends ConsumerState<PeerDetailScreen> {
  Future<void> _rename(Peer peer) async {
    final l10n = AppLocalizations.of(context)!;
    final newLabel = await showPeerRenameDialog(
      context: context,
      currentLabel: peer.label,
    );
    if (newLabel == null || !mounted) {
      return;
    }
    try {
      await ref
          .read(peersControllerProvider(widget.serverId).notifier)
          .renamePeer(peer: peer, newLabel: newLabel);
    } on AppException catch (error) {
      if (mounted) {
        ref.read(recentErrorsProvider.notifier).record(error.code);
        unawaited(
          ref
              .read(preferencesControllerProvider.notifier)
              .recordError(error.code.id, DateTime.now()),
        );
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(localizedErrorMessage(l10n, error.code)),
            action: errorHelpSnackBarAction(context, ref, error.code),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final async = ref.watch(peerProfileProvider(widget.peerId));
    // The peer's label is mutable (rename), so source it from the controller
    // that the rename mutation writes to. Fall back to the FutureProvider's
    // copy on the first frame, before the controller list has resolved.
    final livePeer = ref
        .watch(peersControllerProvider(widget.serverId))
        .value
        ?.where((p) => p.id == widget.peerId)
        .firstOrNull;
    final bundle = async.value;
    final peer = livePeer ?? bundle?.peer;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const BackButtonIcon(),
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go(serverDetailPath(widget.serverId));
            }
          },
        ),
        title: Text(peer?.label ?? l10n.profileTitle),
        actions: [
          if (bundle != null && peer != null)
            IconButton(
              icon: const Icon(Icons.drive_file_rename_outline),
              tooltip: l10n.actionRenamePeer,
              onPressed: () => _rename(peer),
            ),
        ],
      ),
      body: ResponsiveContent(
        child: ProfileContent(
          key: ValueKey((widget.serverId, widget.peerId)),
          serverId: widget.serverId,
          peerLabel: peer?.label,
          bundle: async.whenData(
            (value) => value == null
                ? null
                : (rawConf: value.rawConf, profile: value.profile),
          ),
        ),
      ),
    );
  }
}
