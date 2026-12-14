import 'package:fav/features/peers/data/hive_peer_repository.dart';
import 'package:fav/features/peers/data/secure_peer_secret_repository.dart';
import 'package:fav/features/peers/domain/peer.dart';
import 'package:fav/features/profile/application/validate_stored_profile.dart';
import 'package:fav/features/profile/domain/client_profile.dart';
import 'package:fav/features/servers/data/hive_server_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

/// A loaded peer with its parsed `.conf` and the raw text for QR/share.
typedef PeerProfileBundle = ({
  Peer peer,
  String rawConf,
  ClientProfile profile,
});

/// Loads the bundle for the peer identified by `peerId`:
/// the [Peer] row from the encrypted Hive box, the raw `.conf` from secure
/// storage and the parsed [ClientProfile]. Returns `null` if either the
/// peer row or the secret is missing.
final FutureProviderFamily<PeerProfileBundle?, String> peerProfileProvider =
    FutureProvider.autoDispose.family<PeerProfileBundle?, String>((
      ref,
      peerId,
    ) async {
      final peerRepository = ref.watch(peerRepositoryProvider);
      final peer = await peerRepository.getById(peerId);
      if (peer == null) {
        return null;
      }
      final raw = await ref.watch(peerSecretRepositoryProvider).read(peerId);
      if (raw == null) {
        return null;
      }
      final server = await ref
          .watch(serverRepositoryProvider)
          .getById(peer.serverId);
      final profile = await validateStoredProfile(
        raw,
        installation: server?.installation,
        peer: (
          ipv4Address: peer.ipv4Address,
          ipv6Address: peer.ipv6Address,
          publicKey: peer.publicKey,
        ),
      );
      // Early v2 installs omitted the first peer's IPv6 address. Only repair
      // the record after successful v2 network, address and key validation.
      if (profile.version == 2 && peer.ipv6Address == null) {
        final repaired = peer.copyWith(ipv6Address: profile.ipv6Address);
        await peerRepository.save(repaired);
        return (peer: repaired, rawConf: raw, profile: profile);
      }
      return (peer: peer, rawConf: raw, profile: profile);
    });
