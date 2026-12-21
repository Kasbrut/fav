import 'package:fav/core/persistence/secure_store.dart';
import 'package:fav/core/sharing/profile_share_service.dart';
import 'package:fav/core/theme/app_theme.dart';
import 'package:fav/features/monitoring/application/client_live_status_provider.dart';
import 'package:fav/features/monitoring/domain/client_live_status.dart';
import 'package:fav/features/peers/data/hive_peer_repository.dart';
import 'package:fav/features/peers/data/secure_peer_secret_repository.dart';
import 'package:fav/features/peers/domain/peer.dart';
import 'package:fav/features/peers/presentation/peer_detail_screen.dart';
import 'package:fav/features/profile/data/client_profile_parser.dart';
import 'package:fav/features/profile/data/secure_client_profile_repository.dart';
import 'package:fav/features/profile/presentation/profile_result_screen.dart';
import 'package:fav/features/profile/presentation/widgets/ipv6_profile_status.dart';
import 'package:fav/features/servers/data/hive_server_repository.dart';
import 'package:fav/features/servers/domain/server.dart';
import 'package:fav/features/servers/domain/wireguard_installation.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/in_memory_secure_store.dart';
import '../../../support/server_fakes.dart';
import '../../../support/static_peer_repository.dart';

// 32-byte all-zero base64 key — accepted by the X25519 derivation in the
// async parser (M15-T3). The server/PSK strings are not decoded, so they can
// stay as opaque placeholders.
const String _validConf = '''
[Interface]
PrivateKey = AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=
Address = 10.13.13.2/32, 2606:4700:4700::2/128
DNS = 1.1.1.1, 1.0.0.1
MTU = 1420

[Peer]
PublicKey = AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=
PresharedKey = AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=
Endpoint = vpn.example.com:51820
AllowedIPs = 0.0.0.0/0, ::/0
PersistentKeepalive = 25
''';

class _RecordingShareService implements ProfileShareService {
  String? lastCopied;
  String? lastSharedContent;
  String? lastSharedSubject;
  Rect? lastShareOrigin;
  String? lastSavedName;
  String? lastSavedContent;
  String? savedReturn = 'wireguard-srv-1.conf';
  Exception? saveError;
  Exception? shareError;
  bool shareConfirmed = true;

  @override
  Future<String?> saveProfile({
    required String suggestedName,
    required String content,
  }) async {
    lastSavedName = suggestedName;
    lastSavedContent = content;
    if (saveError != null) {
      throw saveError!;
    }
    return savedReturn;
  }

  @override
  Future<bool> shareProfile({
    required String content,
    required Rect sharePositionOrigin,
    String? subject,
  }) async {
    lastShareOrigin = sharePositionOrigin;
    if (shareError != null) throw shareError!;
    lastSharedContent = content;
    lastSharedSubject = subject;
    return shareConfirmed;
  }

  @override
  Future<void> copyProfile(String content) async {
    lastCopied = content;
  }
}

class _UnavailableServerList extends FakeServerRepository {
  @override
  Future<List<Server>> getAll() async =>
      throw Exception('private server detail');
}

Future<void> _pumpScreen(
  WidgetTester tester, {
  required String serverId,
  required ProfileShareService share,
  String? seedRawConf,
  bool forPeer = false,
  bool failServerList = false,
  String serverLabel = 'vps-test',
  Ipv6Mode ipv6Mode = Ipv6Mode.routed,
}) async {
  // Keep the configuration and copy action visible for interaction tests.
  await tester.binding.setSurfaceSize(const Size(800, 1600));
  addTearDown(() => tester.binding.setSurfaceSize(null));

  final store = InMemorySecureStore();
  final peers = <Peer>[];
  if (forPeer) {
    final parsed = await const ClientProfileParser().parse(_validConf);
    peers.add(
      Peer(
        id: 'peer-1',
        serverId: serverId,
        label: 'phone',
        address: '10.13.13.2/32',
        ipv6Address: '2606:4700:4700::2/128',
        publicKey: parsed.clientPublicKey,
        createdAt: DateTime.utc(2026),
      ),
    );
    if (seedRawConf != null) {
      await SecurePeerSecretRepository(
        store,
      ).save(peerId: 'peer-1', rawConf: seedRawConf);
    }
  } else if (seedRawConf != null) {
    await SecureClientProfileRepository(
      store,
    ).save(serverId: serverId, rawConf: seedRawConf);
  }
  final serverRepository = failServerList
      ? _UnavailableServerList()
      : FakeServerRepository();
  final ipv6Subnet = ipv6Mode == Ipv6Mode.routed
      ? '2606:4700:4700::/64'
      : 'fd12:3456:789a::/64';
  await serverRepository.save(
    testServer(id: serverId, label: serverLabel).copyWith(
      installation: WireguardInstallation(
        interfaceName: 'wg0',
        listenPort: 51820,
        vpnSubnet: '10.13.13.0/24',
        serverPublicKey: 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=',
        peers: const [],
        hardeningApplied: false,
        installedAt: DateTime.utc(2026, 9, 18),
        network: NetworkConfiguration(
          schemaVersion: 2,
          installationId: serverId,
          revision: 1,
          ipv6Mode: ipv6Mode,
          ipv4Subnet: '10.13.13.0/24',
          ipv6Subnet: ipv6Subnet,
          fallbackIpv6Subnet: 'fd12:3456:789a::/64',
          serverIpv6Address: ipv6Subnet.replaceFirst('::/64', '::1/64'),
          capabilityStatus: ipv6Mode == Ipv6Mode.routed
              ? CapabilityStatus.supported
              : CapabilityStatus.unknown,
          capabilityReason: ipv6Mode == Ipv6Mode.routed
              ? 'return_path_verified'
              : 'no_delegated_prefix',
          capabilityCheckedAt: DateTime.utc(2026, 9, 18),
          status: NetworkMetadataStatus.valid,
        ),
      ),
    ),
  );
  await tester.pumpWidget(
    ProviderScope(
      // Surface repository failures immediately instead of waiting for retries.
      retry: (_, _) => null,
      overrides: [
        if (forPeer)
          peerRepositoryProvider.overrideWithValue(StaticPeerRepository(peers)),
        secureStoreProvider.overrideWithValue(store),
        serverRepositoryProvider.overrideWithValue(serverRepository),
        profileShareServiceProvider.overrideWithValue(share),
        // M15-T6: short-circuit the live-status provider so widget tests
        // do not spin up the SSH polling controller.
        clientLiveStatusProvider.overrideWith(
          (ref, key) => const ClientLiveStatusConnected(),
        ),
      ],
      child: MaterialApp(
        theme: lightTheme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: forPeer
            ? PeerDetailScreen(serverId: serverId, peerId: 'peer-1')
            : ProfileResultScreen(serverId: serverId),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('compact large-text profile keeps save and share reachable', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final share = _RecordingShareService();
    await _pumpScreen(
      tester,
      serverId: 'srv-1',
      share: share,
      seedRawConf: _validConf,
    );
    await tester.binding.setSurfaceSize(const Size(320, 480));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.textContaining('PrivateKey'), findsNothing);
    await tester.ensureVisible(find.text('Share'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Share'));
    await tester.pumpAndSettle();
    expect(share.lastSharedContent, _validConf);
    await tester.ensureVisible(find.text('Save'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(share.lastSavedContent, _validConf);
    expect(tester.takeException(), isNull);
  });

  testWidgets('renders QR, parsed details and the live status banner', (
    tester,
  ) async {
    final share = _RecordingShareService();
    await _pumpScreen(
      tester,
      serverId: 'srv-1',
      share: share,
      seedRawConf: _validConf,
    );

    // The banner is now driven by the monitoring provider — overridden
    // above to Connected, so the success text is rendered.
    expect(find.text('Connected'), findsOneWidget);
    expect(find.text('IPv6 routed through the VPN'), findsOneWidget);
    expect(find.text('Server configuration verified by FAV'), findsOneWidget);
    expect(
      find.text('Import on the destination client not verified'),
      findsOneWidget,
    );
    expect(find.text('vpn.example.com:51820'), findsOneWidget);
    expect(find.text('10.13.13.2/32'), findsNWidgets(2));
    expect(find.textContaining('0.0.0.0/0'), findsOneWidget);
    expect(find.textContaining('::/0'), findsOneWidget);
    expect(find.text('1420'), findsOneWidget);
    expect(find.text('25s'), findsOneWidget);
    // The raw .conf is hidden behind the "Show .conf" toggle by default.
    expect(find.text('Show .conf'), findsOneWidget);
    expect(find.textContaining('PrivateKey'), findsNothing);
  });

  testWidgets('shows blocked mode and keeps the client warning explicit', (
    tester,
  ) async {
    await _pumpScreen(
      tester,
      serverId: 'srv-1',
      share: _RecordingShareService(),
      seedRawConf: _validConf.replaceAll(
        '2606:4700:4700::',
        'fd12:3456:789a::',
      ),
      ipv6Mode: Ipv6Mode.blocked,
    );

    expect(find.text('IPv6 blocked inside the VPN'), findsOneWidget);
    expect(find.text('Check protection on your device'), findsOneWidget);
  });

  testWidgets('Show .conf reveals the raw configuration', (tester) async {
    final share = _RecordingShareService();
    await _pumpScreen(
      tester,
      serverId: 'srv-1',
      share: share,
      seedRawConf: _validConf,
    );

    await tester.tap(find.text('Show .conf'));
    await tester.pumpAndSettle();

    expect(find.text('Hide .conf'), findsOneWidget);
    expect(
      find.textContaining(
        'PrivateKey = AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=',
      ),
      findsOneWidget,
    );
  });

  testWidgets('Copy calls the share service and shows a snackbar', (
    tester,
  ) async {
    final share = _RecordingShareService();
    await _pumpScreen(
      tester,
      serverId: 'srv-1',
      share: share,
      seedRawConf: _validConf,
    );

    await tester.tap(find.text('Copy'));
    await tester.pumpAndSettle();

    expect(share.lastCopied, _validConf);
    expect(
      find.text('Profile exported from FAV in this session'),
      findsOneWidget,
    );
    expect(find.textContaining('Profile copied to clipboard'), findsOneWidget);
    // The snackbar must warn the user that the clipboard now holds a secret
    // (security review M2 follow-up).
    expect(
      find.descendant(
        of: find.byType(SnackBar),
        matching: find.textContaining('private key'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('Share invokes the OS share sheet with the raw .conf', (
    tester,
  ) async {
    final share = _RecordingShareService();
    await _pumpScreen(
      tester,
      serverId: 'srv-1',
      share: share,
      seedRawConf: _validConf,
    );

    await tester.tap(find.text('Share'));
    await tester.pumpAndSettle();

    expect(share.lastSharedContent, _validConf);
    expect(share.lastSharedSubject, 'WireGuard client profile');
    expect(share.lastShareOrigin, isNotNull);
    expect(share.lastShareOrigin!.isEmpty, isFalse);
  });

  testWidgets('Save writes a WireGuard-valid .conf named after the server', (
    tester,
  ) async {
    final share = _RecordingShareService();
    await _pumpScreen(
      tester,
      serverId: 'srv-1',
      share: share,
      seedRawConf: _validConf,
      serverLabel: 'home-vpn',
    );

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(share.lastSavedName, 'home-vpn.conf');
    expect(share.lastSavedContent, _validConf);
  });

  testWidgets('shows the empty-state when no profile is saved', (tester) async {
    final share = _RecordingShareService();
    await _pumpScreen(tester, serverId: 'srv-1', share: share);

    expect(find.text('No client profile saved'), findsOneWidget);
    expect(find.text('Copy'), findsNothing);
  });
  testWidgets('Share failure is shown without exposing platform details', (
    tester,
  ) async {
    final share = _RecordingShareService()
      ..shareError = Exception('secret platform detail');
    await _pumpScreen(
      tester,
      serverId: 'srv-1',
      share: share,
      seedRawConf: _validConf,
    );
    await tester.tap(find.text('Share'));
    await tester.pumpAndSettle();
    expect(
      find.text('Could not export the profile. Try again.'),
      findsOneWidget,
    );
    expect(find.textContaining('secret platform detail'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('peer copy and share use the peer configuration', (tester) async {
    final share = _RecordingShareService();
    await _pumpScreen(
      tester,
      serverId: 'srv-1',
      share: share,
      forPeer: true,
      seedRawConf: _validConf,
    );
    await tester.tap(find.text('Copy'));
    await tester.pumpAndSettle();
    expect(share.lastCopied, _validConf);
    await tester.tap(find.text('Share'));
    await tester.pumpAndSettle();
    expect(share.lastSharedContent, _validConf);
    expect(share.lastShareOrigin?.isEmpty, isFalse);
  });

  for (final forPeer in [false, true]) {
    group(forPeer ? 'peer' : 'server', () {
      testWidgets('only confirmed sharing marks the profile exported', (
        tester,
      ) async {
        final share = _RecordingShareService()..shareConfirmed = false;
        await _pumpScreen(
          tester,
          serverId: 'srv-1',
          share: share,
          forPeer: forPeer,
          seedRawConf: _validConf,
        );
        bool exported() => tester
            .widget<Ipv6ProfileStatus>(find.byType(Ipv6ProfileStatus))
            .profileExported;
        await tester.tap(find.text('Share'));
        await tester.pumpAndSettle();
        expect(exported(), isFalse);
        expect(find.byType(SnackBar), findsNothing);
        share.shareConfirmed = true;
        await tester.tap(find.text('Share'));
        await tester.pumpAndSettle();
        expect(exported(), isTrue);
      });
      testWidgets('a failed server lookup blocks saving and hides details', (
        tester,
      ) async {
        final share = _RecordingShareService();
        await _pumpScreen(
          tester,
          serverId: 'srv-1',
          share: share,
          forPeer: forPeer,
          seedRawConf: _validConf,
          failServerList: true,
        );
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
        expect(share.lastSavedName, isNull);
        expect(
          find.text('Could not export the profile. Try again.'),
          findsOneWidget,
        );
        expect(find.textContaining('private server detail'), findsNothing);
        expect(tester.takeException(), isNull);
      });
      testWidgets('cancelled save leaves export pending, retry succeeds', (
        tester,
      ) async {
        final share = _RecordingShareService()..savedReturn = null;
        await _pumpScreen(
          tester,
          serverId: 'srv-1',
          share: share,
          forPeer: forPeer,
          seedRawConf: _validConf,
        );
        bool exported() => tester
            .widget<Ipv6ProfileStatus>(find.byType(Ipv6ProfileStatus))
            .profileExported;
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
        expect(
          share.lastSavedName,
          forPeer ? 'vps-test-phone.conf' : 'vps-test.conf',
        );
        expect(share.lastSavedContent, _validConf);
        expect(exported(), isFalse);
        expect(find.byType(SnackBar), findsNothing);
        share.savedReturn = 'saved.conf';
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
        expect(exported(), isTrue);
      });
      testWidgets('save errors are generic and leave export pending', (
        tester,
      ) async {
        final share = _RecordingShareService()
          ..saveError = Exception('sensitive path');
        await _pumpScreen(
          tester,
          serverId: 'srv-1',
          share: share,
          forPeer: forPeer,
          seedRawConf: _validConf,
        );
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
        expect(
          find.text('Could not export the profile. Try again.'),
          findsOneWidget,
        );
        expect(find.textContaining('sensitive path'), findsNothing);
        expect(
          tester
              .widget<Ipv6ProfileStatus>(find.byType(Ipv6ProfileStatus))
              .profileExported,
          isFalse,
        );
      });
    });
  }
}
