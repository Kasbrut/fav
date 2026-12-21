import 'package:fav/core/errors/app_exception.dart';
import 'package:fav/core/router/app_router.dart';
import 'package:fav/core/theme/app_dimens.dart';
import 'package:fav/core/widgets/app_card.dart';
import 'package:fav/core/widgets/app_group.dart';
import 'package:fav/core/widgets/primary_button.dart';
import 'package:fav/core/widgets/section_header.dart';
import 'package:fav/features/help/presentation/error_help_link.dart';
import 'package:fav/features/install/domain/ssh_client.dart';
import 'package:fav/features/monitoring/application/monitor_polling_controller.dart';
import 'package:fav/features/monitoring/domain/peer_snapshot.dart';
import 'package:fav/features/peers/application/peers_controller.dart';
import 'package:fav/features/peers/domain/peer.dart';
import 'package:fav/features/peers/presentation/widgets/peer_list_tile.dart';
import 'package:fav/features/peers/presentation/widgets/peer_rename_dialog.dart';
import 'package:fav/features/peers/presentation/widgets/peer_revoke_confirm_dialog.dart';
import 'package:fav/features/servers/domain/server.dart';
import 'package:fav/features/servers/presentation/widgets/host_key_dialog.dart';
import 'package:fav/features/servers/presentation/widgets/password_prompt_dialog.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Recency window matching M15's `ClientLiveStatusBanner`.
const Duration _handshakeFreshWindow = Duration(minutes: 3);

/// The peers section embedded in `ServerDetailScreen`: list with live status,
/// rename + revoke overflow actions, and the "Add peer" CTA.
class PeersListSection extends ConsumerWidget {
  /// Creates a [PeersListSection] for the server identified by [server].
  const PeersListSection({
    required this.server,
    this.showAddButton = true,
    super.key,
  });

  /// Omit the inline action if the server page already presents it.
  final bool showAddButton;

  /// Server whose peers are shown and whose credentials authorize revocation.
  final Server server;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final async = ref.watch(peersControllerProvider(server.id));
    final monitor = ref.watch(monitorPollingControllerProvider(server.id));
    final snapshot = monitor.snapshot;

    return Column(
      key: const Key('peers-section'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          label: async.value == null
              ? l10n.peersSectionTitle
              : '${l10n.peersSectionTitle} · ${async.value!.length}',
        ),
        const SizedBox(height: AppSpacing.sm),
        SizedBox(
          width: double.infinity,
          child: async.when(
            loading: () => const AppCard(
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (_, _) => AppCard(child: Text(l10n.errPeerParseFailed)),
            data: (peers) =>
                _PeerList(server: server, peers: peers, snapshot: snapshot),
          ),
        ),
        if (showAddButton) ...[
          const SizedBox(height: AppSpacing.md),
          PrimaryButton(
            label: l10n.actionAddPeer,
            icon: Icons.person_add_alt_1_outlined,
            onPressed: () => context.push(addPeerPath(server.id)),
          ),
        ],
      ],
    );
  }
}

class _PeerList extends ConsumerWidget {
  const _PeerList({
    required this.server,
    required this.peers,
    required this.snapshot,
  });

  final Server server;
  final List<Peer> peers;
  final PeersStateSnapshot? snapshot;

  PeerLiveStatus _statusFor(Peer peer) {
    final snap = snapshot;
    if (snap == null) {
      return PeerLiveStatus.unknown;
    }
    final match = snap.peers.where((p) => p.publicKey == peer.publicKey);
    if (match.isEmpty) {
      return PeerLiveStatus.offline;
    }
    final entry = match.first;
    if (entry.latestHandshake <= 0) {
      return PeerLiveStatus.offline;
    }
    final handshakeAt = DateTime.fromMillisecondsSinceEpoch(
      entry.latestHandshake * 1000,
      isUtc: true,
    );
    final age = snap.generatedAt.toUtc().difference(handshakeAt);
    return age <= _handshakeFreshWindow
        ? PeerLiveStatus.online
        : PeerLiveStatus.offline;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    if (peers.isEmpty) {
      return AppCard(
        child: Text(
          l10n.peersEmptyHint,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      );
    }
    return AppGroup(
      children: [
        for (final peer in peers)
          PeerListTile(
            peer: peer,
            status: _statusFor(peer),
            onTap: () => context.push(peerDetailPath(server.id, peer.id)),
            onRename: () => _onRename(context, ref, peer),
            onRevoke: () => _onRevoke(context, ref, peer),
          ),
      ],
    );
  }

  Future<void> _onRename(BuildContext context, WidgetRef ref, Peer peer) async {
    final newLabel = await showPeerRenameDialog(
      context: context,
      currentLabel: peer.label,
    );
    if (newLabel == null || !context.mounted) {
      return;
    }
    try {
      await ref
          .read(peersControllerProvider(server.id).notifier)
          .renamePeer(peer: peer, newLabel: newLabel);
    } on AppException catch (error) {
      if (context.mounted) {
        showErrorSnackBar(context, ref, error.code);
      }
    }
  }

  Future<void> _onRevoke(BuildContext context, WidgetRef ref, Peer peer) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showPeerRevokeConfirmDialog(
      context: context,
      peer: peer,
    );
    if (!(confirmed ?? false) || !context.mounted) {
      return;
    }
    final password = await showPasswordPrompt(
      context,
      '${server.username}@${server.host}',
    );
    if (password == null || password.isEmpty || !context.mounted) {
      return;
    }
    try {
      await ref
          .read(peersControllerProvider(server.id).notifier)
          .revokePeer(peer: peer, password: password);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.peerRevokedSnack(peer.label))),
        );
      }
    } on HostKeyUnknownException catch (pending) {
      // Confirm-pin-retry, like every interactive SSH entry point (M3).
      if (!context.mounted) return;
      if (await confirmPendingHostKey(context, ref, pending) &&
          context.mounted) {
        await _onRevoke(context, ref, peer);
      }
      return;
    } on AppException catch (error) {
      if (context.mounted) {
        showErrorSnackBar(context, ref, error.code);
      }
    } on Object {
      if (context.mounted) {
        showErrorSnackBar(context, ref, ErrorCode.connHostUnreachable);
      }
    }
  }
}
