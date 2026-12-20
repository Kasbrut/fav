import 'package:fav/features/profile/application/validate_stored_profile.dart';
import 'package:fav/features/profile/data/secure_client_profile_repository.dart';
import 'package:fav/features/profile/domain/client_profile.dart';
import 'package:fav/features/servers/data/hive_server_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

/// The raw `.conf` plus its parsed form, fetched from secure storage.
typedef ClientProfileBundle = ({String rawConf, ClientProfile profile});

/// Loads the client profile saved under a given server id (spec §8.6).
///
/// Returns `null` when no profile has been persisted for the server; throws
/// when the stored text fails to parse (corrupted storage).
final FutureProviderFamily<ClientProfileBundle?, String> clientProfileProvider =
    FutureProvider.autoDispose.family<ClientProfileBundle?, String>((
      ref,
      serverId,
    ) async {
      final raw = await ref
          .watch(clientProfileRepositoryProvider)
          .getRaw(serverId);
      if (raw == null) {
        return null;
      }
      final server = await ref
          .watch(serverRepositoryProvider)
          .getById(serverId);
      final profile = await validateStoredProfile(
        raw,
        installation: server?.installation,
      );
      return (rawConf: raw, profile: profile);
    });
