import 'dart:async';

import 'package:fav/core/errors/app_exception.dart';
import 'package:fav/core/persistence/secure_store.dart';
import 'package:fav/features/peers/application/peer_secret_provider.dart';
import 'package:fav/features/peers/data/hive_peer_repository.dart';
import 'package:fav/features/peers/data/secure_peer_secret_repository.dart';
import 'package:fav/features/peers/domain/peer.dart';
import 'package:fav/features/profile/application/client_profile_provider.dart';
import 'package:fav/features/profile/data/client_profile_parser.dart';
import 'package:fav/features/profile/data/secure_client_profile_repository.dart';
import 'package:fav/features/profile/domain/client_profile_repository.dart';
import 'package:fav/features/servers/data/hive_server_repository.dart';
import 'package:fav/features/servers/domain/wireguard_installation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/in_memory_secure_store.dart';
import '../../../support/server_fakes.dart';
import '../../../support/static_peer_repository.dart';

class _RecordingPeers extends StaticPeerRepository {
  _RecordingPeers(Peer peer) : super([peer]);
  final writes = <Peer>[];

  @override
  Future<void> save(Peer peer) async => writes.add(peer);
}

class _Profiles implements ClientProfileRepository {
  _Profiles(this.raw);

  String? raw;

  @override
  Future<void> delete(String serverId) async => raw = null;

  @override
  Future<String?> getRaw(String serverId) async => raw;

  @override
  Future<void> save({required String serverId, required String rawConf}) async {
    raw = rawConf;
  }
}

void main() {
  test(
    'invalid and future v2 metadata block profile export before parsing',
    () async {
      for (final network in [
        const NetworkConfiguration(
          schemaVersion: 2,
          status: NetworkMetadataStatus.invalid,
        ),
        const NetworkConfiguration(
          schemaVersion: 3,
          status: NetworkMetadataStatus.unsupported,
        ),
      ]) {
        final servers = FakeServerRepository();
        await servers.save(
          testServer().copyWith(
            installation: WireguardInstallation(
              interfaceName: 'wg0',
              listenPort: 51820,
              vpnSubnet: '10.13.13.0/24',
              serverPublicKey: 'key',
              peers: const [],
              hardeningApplied: false,
              installedAt: DateTime.utc(2026),
              network: network,
            ),
          ),
        );
        final container = ProviderContainer(
          overrides: [
            serverRepositoryProvider.overrideWithValue(servers),
            clientProfileRepositoryProvider.overrideWithValue(
              _Profiles('corrupt profile that must not be exported'),
            ),
          ],
        );
        addTearDown(container.dispose);
        final error = Completer<Object>();
        final subscription = container.listen(clientProfileProvider('srv-1'), (
          _,
          next,
        ) {
          if (next.hasError && !error.isCompleted) {
            error.complete(next.error!);
          }
        }, fireImmediately: true);
        addTearDown(subscription.close);

        expect(
          await error.future,
          isA<AppException>().having(
            (error) => error.code,
            'code',
            ErrorCode.scriptInvalid,
          ),
        );
      }
    },
  );

  const key = 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=';
  const raw =
      '''
[Interface]
PrivateKey = $key
Address = 10.13.13.2/32, fd12:3456:789a::2/128
DNS = 1.1.1.1
MTU = 1420
[Peer]
PublicKey = $key
PresharedKey = $key
Endpoint = vpn.example.org:51820
AllowedIPs = 0.0.0.0/0, ::/0
''';

  Future<FakeServerRepository> v2Servers() async {
    final servers = FakeServerRepository();
    await servers.save(
      testServer().copyWith(
        installation: WireguardInstallation(
          interfaceName: 'wg0',
          listenPort: 51820,
          vpnSubnet: '10.13.13.0/24',
          serverPublicKey: key,
          peers: const [],
          hardeningApplied: false,
          installedAt: DateTime.utc(2026),
          network: NetworkConfiguration(
            schemaVersion: 2,
            installationId: 'installation-1',
            revision: 1,
            ipv6Mode: Ipv6Mode.blocked,
            ipv4Subnet: '10.13.13.0/24',
            ipv6Subnet: 'fd12:3456:789a::/64',
            fallbackIpv6Subnet: 'fd12:3456:789a::/64',
            serverIpv6Address: 'fd12:3456:789a::1/64',
            capabilityStatus: CapabilityStatus.unknown,
            capabilityReason: 'no_delegated_prefix',
            capabilityCheckedAt: DateTime.utc(2026, 9, 17),
            status: NetworkMetadataStatus.valid,
          ),
        ),
      ),
    );
    return servers;
  }

  test('valid matching v2 metadata releases a dual-stack profile', () async {
    final servers = await v2Servers();
    final container = ProviderContainer(
      overrides: [
        serverRepositoryProvider.overrideWithValue(servers),
        clientProfileRepositoryProvider.overrideWithValue(_Profiles(raw)),
      ],
    );
    addTearDown(container.dispose);
    final subscription = container.listen(
      clientProfileProvider('srv-1'),
      (_, _) {},
    );
    addTearDown(subscription.close);

    final bundle = await container.read(clientProfileProvider('srv-1').future);
    expect(bundle?.profile.version, 2);
    expect(bundle?.profile.ipv6Address, 'fd12:3456:789a::2/128');
  });

  test(
    'both export paths reject a mismatched server key without repair',
    () async {
      final altered = raw.replaceFirst(
        'PublicKey = $key',
        'PublicKey = B${key.substring(1)}',
      );
      final peer = await _peerFor(raw);
      final peers = _RecordingPeers(peer);
      final container = await _containerFor(await v2Servers(), peers, altered);
      await expectLater(
        container.read(clientProfileProvider('srv-1').future),
        throwsA(_invalid),
      );
      await expectLater(
        container.read(peerProfileProvider(peer.id).future),
        throwsA(_invalid),
      );
      expect(peers.writes, isEmpty);
    },
  );

  test('peer-specific mismatches block export before IPv6 repair', () async {
    final original = await _peerFor(raw);
    for (final peer in [
      original.copyWith(publicKey: key),
      original.copyWith(address: '10.13.13.3/32'),
      original.copyWith(ipv6Address: 'fd12:3456:789a::3/128'),
    ]) {
      final peers = _RecordingPeers(peer);
      final container = await _containerFor(await v2Servers(), peers, raw);
      await expectLater(
        container.read(peerProfileProvider(peer.id).future),
        throwsA(_invalid),
      );
      expect(peers.writes, isEmpty);
    }
  });

  test('missing network metadata keeps legacy reads free of repairs', () async {
    final servers = FakeServerRepository();
    await servers.save(testServer());
    final peer = await _peerFor(raw);
    final peers = _RecordingPeers(peer);
    final container = await _containerFor(servers, peers, raw);
    final serverBundle = await container.read(
      clientProfileProvider('srv-1').future,
    );
    final peerBundle = await container.read(
      peerProfileProvider(peer.id).future,
    );
    expect(serverBundle?.profile.version, 1);
    expect(peerBundle?.profile.version, 1);
    expect(peers.writes, isEmpty);
  });
}

final Matcher _invalid = isA<AppException>().having(
  (e) => e.code,
  'code',
  ErrorCode.scriptInvalid,
);

Future<Peer> _peerFor(String raw) async {
  final profile = await const ClientProfileParser().parse(raw);
  return Peer(
    id: 'peer-1',
    serverId: 'srv-1',
    label: 'phone',
    address: profile.address,
    publicKey: profile.clientPublicKey,
    createdAt: DateTime.utc(2026),
  );
}

Future<ProviderContainer> _containerFor(
  FakeServerRepository servers,
  _RecordingPeers peers,
  String raw,
) async {
  final store = InMemorySecureStore();
  await SecurePeerSecretRepository(store).save(peerId: 'peer-1', rawConf: raw);
  final container = ProviderContainer(
    retry: (_, _) => null,
    overrides: [
      serverRepositoryProvider.overrideWithValue(servers),
      clientProfileRepositoryProvider.overrideWithValue(_Profiles(raw)),
      peerRepositoryProvider.overrideWithValue(peers),
      secureStoreProvider.overrideWithValue(store),
    ],
  );
  addTearDown(container.dispose);
  return container;
}
