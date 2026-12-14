import 'package:fav/core/errors/app_exception.dart';
import 'package:fav/features/profile/data/client_profile_parser.dart';
import 'package:fav/features/profile/domain/client_profile.dart';
import 'package:fav/features/profile/domain/profile_contract_validator.dart';
import 'package:fav/features/servers/domain/wireguard_installation.dart';

/// Parses a stored profile before display or export. Only legacy installations
/// can skip the v2 checks. Peer exports also bind the profile to its owner.
Future<ClientProfile> validateStoredProfile(
  String raw, {
  required WireguardInstallation? installation,
  ({String ipv4Address, String? ipv6Address, String publicKey})? peer,
}) async {
  const parser = ClientProfileParser();
  final network = installation?.network;
  if (network == null || network.status == NetworkMetadataStatus.legacy) {
    return await parser.parse(raw);
  }
  if (!network.isStructurallyValidV2) {
    throw AppException(
      ErrorCode.scriptInvalid,
      detail:
          'profile export blocked by ${network.status.name} network metadata',
    );
  }
  final profile = await parser.parse(
    raw,
    requireV2: true,
    ipv6Mode: network.ipv6Mode,
  );
  final problem = profileV2Problem(
    profile: profile,
    network: network,
    expectedIpv4Address: peer?.ipv4Address,
    expectedIpv6Address: peer?.ipv6Address,
    expectedClientPublicKey: peer?.publicKey,
    expectedServerPublicKey: installation?.serverPublicKey,
  );
  if (problem != null) {
    throw AppException(ErrorCode.scriptInvalid, detail: problem);
  }
  return profile;
}
