import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:fav/core/crypto/sha256_hasher.dart';
import 'package:fav/core/diagnostics/diagnostic_event.dart';
import 'package:fav/core/diagnostics/diagnostic_journal.dart';
import 'package:fav/core/persistence/app_database.dart';
import 'package:fav/features/install/data/keys/ssh_key_repository.dart';
import 'package:fav/features/install/data/scripts/hive_user_script_repository.dart';
import 'package:fav/features/install/data/ssh/host_key_store.dart';
import 'package:fav/features/install/domain/user_script.dart';
import 'package:fav/features/peers/data/hive_peer_repository.dart';
import 'package:fav/features/peers/data/legacy_peer_migrator.dart';
import 'package:fav/features/peers/data/secure_peer_secret_repository.dart';
import 'package:fav/features/peers/domain/peer.dart';
import 'package:fav/features/servers/data/hive_server_repository.dart';
import 'package:fav/features/servers/domain/host_key_fingerprint.dart';
import 'package:fav/features/servers/domain/server.dart';
import 'package:fav/features/settings/application/backup_service.dart';
import 'package:fav/features/settings/data/backup_codec.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';

import '../../support/fake_effective_scripts.dart';
import '../../support/in_memory_secure_store.dart';

class _FailingStore extends InMemorySecureStore {
  bool failRestore = false;
  bool failCleanup = false;
  bool failRollback = false;

  @override
  Future<void> write(String key, String value) async {
    await super.write(key, value);
    if (failRestore && key == 'client_profile:server-1') {
      failRestore = false;
      throw StateError('write failed after mutation');
    }
  }

  @override
  Future<void> delete(String key) async {
    await super.delete(key);
    if ((failCleanup && key == 'backup_restore_undo') ||
        (failRollback && key == 'client_profile:server-1')) {
      failCleanup = false;
      failRollback = false;
      throw StateError('interrupted cleanup');
    }
  }
}

void main() {
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('fav_backup_test_');
    Hive.init(tempDir.path);
  });

  tearDown(() async {
    await Hive.close();
    tempDir.deleteSync(recursive: true);
  });

  Future<AppDatabase> database(String prefix) async {
    Future<Box<Map<dynamic, dynamic>>> box(String name) =>
        Hive.openBox<Map<dynamic, dynamic>>('${prefix}_$name');
    return AppDatabase(
      serversBox: await box('servers'),
      runsBox: await box('runs'),
      scriptsBox: await box('scripts'),
      monitoringEventsBox: await box('monitoring'),
      peersBox: await box('peers'),
      preferencesBox: await box('preferences'),
    );
  }

  BackupCodec codec() =>
      BackupCodec(memoryKiB: 8 * 1024, iterations: 1, random: Random(42));

  test('device diagnostics never enter a decrypted backup', () async {
    final store = InMemorySecureStore();
    final journal = DiagnosticJournal();
    await journal.open(store);
    addTearDown(journal.destroy);
    final box = Hive.box<String>(diagnosticBoxName);
    await box.add(
      jsonEncode(
        DiagnosticRecord(
          DateTime.now(),
          const DiagnosticEvent(DiagnosticKind.packageBaselineMissing),
        ).toMap(),
      ),
    );
    expect(await journal.read(), hasLength(1));
    final cipher = codec();
    final service = BackupService(
      await database('device'),
      store,
      codec: cipher,
    );
    const password = 'a synthetic backup password';
    final data = await cipher.decrypt(
      bytes: await service.create(password),
      password: password,
    );
    expect(jsonEncode(data), isNot(contains('packageBaselineMissing')));
    expect(jsonEncode(data), isNot(contains(diagnosticBoxName)));
  });

  test('backup preserves existing and orphaned script keys', () async {
    final source = await database('source');
    final scripts = HiveUserScriptRepository(source.scriptsBox);
    for (final id in [
      'install_wireguard.sh',
      'modules/10_install_pkgs.sh',
      'scope/debian/13/modules/10_install_pkgs.sh',
      'old/path.sh',
    ]) {
      await scripts.save(
        UserScript.fromContent(
          id: id,
          content: '# $id',
          createdAt: DateTime.utc(2026),
        ),
      );
    }
    const module = 'modules/60_firewall.sh';
    for (final id in [
      module,
      'scope/debian/$module',
      'scope/debian/13/$module',
      'scope/debian/11/$module',
      'common/$module',
    ]) {
      await scripts.save(
        UserScript.fromContent(
          id: id,
          content: '# $id',
          originalHash: sha256Hex(utf8.encode('# $module\n')),
          createdAt: DateTime.utc(2026),
        ),
      );
    }
    const password = 'a strong backup password';
    final bytes = await BackupService(
      source,
      InMemorySecureStore(),
      codec: codec(),
    ).create(password);
    final target = await database('destination');
    await BackupService(
      target,
      InMemorySecureStore(),
      codec: codec(),
    ).restore(bytes, password);
    final restored = HiveUserScriptRepository(target.scriptsBox);
    // Opening the restored catalog must never rewrite old keys or activate
    // unknown releases and physical asset paths.
    for (var i = 0; i < 2; i++) {
      final resolver = fakeResolver(restored);
      for (final (scope, owner) in [
        ('debian/13', 'scope/debian/13/$module'),
        ('debian/12', 'scope/debian/$module'),
        ('ubuntu/24.04', module),
      ]) {
        expect(
          utf8.decode(await resolver.bytesFor('$scope/$module')),
          '# $owner',
        );
      }
      expect(await restored.getAll(), unorderedEquals(await scripts.getAll()));
    }
    await target.scriptsBox.put(
      'install_wireguard.sh',
      target.scriptsBox.get('old/path.sh')!,
    );
    expect(await restored.getById('install_wireguard.sh'), isNull);
  });

  test(
    'restores server, trust anchor, SSH identity and peer profile',
    () async {
      final sourceDb = await database('source');
      final sourceStore = InMemorySecureStore();
      final server = Server(
        id: 'server-1',
        label: 'Test server',
        host: 'vpn.example.com',
        sshPort: 22,
        username: 'admin',
        sshKeyId: 'server-1',
        createdAt: DateTime.utc(2026, 10, 8),
      );
      final peer = Peer(
        id: 'peer-1',
        serverId: server.id,
        label: 'Phone',
        address: '10.13.13.2/32',
        publicKey: '${List.filled(43, 'A').join()}=',
        createdAt: DateTime.utc(2026, 10, 8),
      );
      await HiveServerRepository(sourceDb.serversBox).save(server);
      await HivePeerRepository(sourceDb.peersBox).save(peer);
      await SecureSshKeyRepository(
        sourceStore,
      ).getOrCreate(serverId: server.id, comment: 'fav@server-1');
      await HostKeyStore(sourceStore).pin(
        HostKeyFingerprint(
          host: server.host,
          port: server.sshPort,
          keyType: 'ssh-ed25519',
          hashAlgorithm: 'sha256',
          fingerprint: 'fingerprint',
          pinnedAt: DateTime.utc(2026, 10, 8),
        ),
      );
      await SecurePeerSecretRepository(
        sourceStore,
      ).save(peerId: peer.id, rawConf: '[Interface]\nPrivateKey = secret');

      final source = BackupService(sourceDb, sourceStore, codec: codec());
      final bytes = await source.create('a strong backup password');

      final destinationDb = await database('destination');
      final destinationStore = InMemorySecureStore();
      final destination = BackupService(
        destinationDb,
        destinationStore,
        codec: codec(),
      );
      final summary = await destination.restore(
        bytes,
        'a strong backup password',
      );

      expect(summary.serverCount, 1);
      expect(summary.peerCount, 1);
      expect(
        await HiveServerRepository(destinationDb.serversBox).getById(server.id),
        isNotNull,
      );
      expect(
        await HostKeyStore(
          destinationStore,
        ).lookup(server.host, server.sshPort),
        isNotNull,
      );
      expect(
        await SecureSshKeyRepository(destinationStore).get(server.id),
        isNotNull,
      );
      expect(
        await SecurePeerSecretRepository(destinationStore).read(peer.id),
        contains('PrivateKey'),
      );
    },
  );

  test(
    'a dual-stack legacy profile migrates once and survives a new backup',
    () async {
      // Keep the old wire format independent of today's serializers.
      const date = '2026-10-08T00:00:00.000Z';
      const profile = '''
[Interface]
PrivateKey = AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=
Address = 10.13.13.2/32, fd13::2/128
DNS = 1.1.1.1
MTU = 1420

[Peer]
PublicKey = AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=
Endpoint = vpn.example.invalid:51820
AllowedIPs = 0.0.0.0/0
''';
      const password = 'synthetic migration test';
      final bytes = await codec().encrypt(
        password: password,
        payload: const {
          'schemaVersion': 1,
          'createdAt': date,
          'boxes': {
            'servers': [
              {
                'key': 's1',
                'value': {
                  'id': 's1',
                  'label': 'Legacy server',
                  'host': 'vpn.example.invalid',
                  'sshPort': 2222,
                  'username': 'admin',
                  'createdAt': date,
                },
              },
            ],
            'peers': <Object?>[],
            'runs': <Object?>[],
            'scripts': <Object?>[],
            'preferences': <Object?>[],
          },
          'secure': {
            'hostKeys': <String, Object?>{},
            'sshKeySeeds': <String, Object?>{},
            'peerProfiles': <String, Object?>{},
            'legacyProfiles': {'s1': profile},
          },
        },
      );
      final store = InMemorySecureStore();
      final service = BackupService(
        await database('legacy'),
        store,
        codec: codec(),
      );
      await service.restore(bytes, password);
      await Hive.close();

      Future<Peer> boot(
        String name,
        InMemorySecureStore storage,
        int expected,
      ) async {
        final db = await database(name);
        final backup = BackupService(db, storage, codec: codec());
        await backup.recoverInterruptedRestore();
        final peers = HivePeerRepository(db.peersBox);
        final secrets = SecurePeerSecretRepository(storage);
        final migrator = LegacyPeerMigrator(
          serverRepository: HiveServerRepository(db.serversBox),
          peerRepository: peers,
          peerSecretRepository: secrets,
          secureStore: storage,
        );
        expect(await migrator.migrate(firstClientLabel: 'Phone'), expected);
        final peer = (await peers.getByServerId('s1')).single;
        expect(peer.address, '10.13.13.2/32');
        expect(peer.ipv6Address, 'fd13::2/128');
        expect(await secrets.read(peer.id), profile);
        expect(await storage.read('client_profile:s1'), isNull);
        expect(backup.pendingRestore?.serverIds, ['s1']);
        return peer;
      }

      final first = await boot('legacy', store, 1);
      await Hive.close();
      expect((await boot('legacy', store, 0)).id, first.id);

      final migrated = BackupService(
        await database('legacy'),
        store,
        codec: codec(),
      );
      final next = InMemorySecureStore();
      final target = BackupService(
        await database('target'),
        next,
        codec: codec(),
      );
      final summary = await target.restore(
        await migrated.create(password),
        password,
      );
      expect(summary.peerCount, 1);
      await Hive.close();
      expect((await boot('target', next, 0)).id, first.id);
    },
  );

  test('refuses to merge into an installation containing data', () async {
    final db = await database('occupied');
    await db.scriptsBox.put('custom', <String, Object?>{'id': 'custom'});
    final service = BackupService(db, InMemorySecureStore(), codec: codec());

    expect(service.hasRestorableData, isTrue);
  });

  test('persists and completes resumable online verification', () async {
    final db = await database('pending');
    final service = BackupService(db, InMemorySecureStore(), codec: codec());

    await service.beginOnlineRestore(
      serverIds: const ['one', 'two'],
      rotateSshKeys: true,
      revokePeers: true,
    );
    expect(service.pendingRestore?.serverIds, ['one', 'two']);
    await service.recoverInterruptedRestore(); // Legacy marker has no journal.
    expect(service.pendingRestore?.rotateSshKeys, isTrue);
    expect(service.pendingRestore?.revokePeers, isTrue);

    await service.completeOnlineRestoreFor('one');
    expect(service.pendingRestore?.serverIds, ['two']);

    await service.completeOnlineRestoreFor('two');
    expect(service.pendingRestore, isNull);
  });

  test(
    'ordinary write failure rolls back originals and retains options',
    () async {
      final sourceDb = await database('source');
      final sourceStore = InMemorySecureStore();
      await sourceStore.write('client_profile:server-1', 'new profile');
      await HiveServerRepository(sourceDb.serversBox).save(
        Server(
          id: 'server-1',
          label: 'Test',
          host: 'vpn.example.com',
          sshPort: 22,
          username: 'admin',
          createdAt: DateTime.utc(2026, 10, 8),
        ),
      );
      final bytes = await BackupService(
        sourceDb,
        sourceStore,
        codec: codec(),
      ).create('backup password');
      final db = await database('destination');
      await db.preferencesBox.put('existing', {'themeMode': 'dark'});
      final store = _FailingStore();
      await store.write('client_profile:server-1', 'original profile');
      store.failRestore = true;
      final service = BackupService(db, store, codec: codec());
      await expectLater(
        service.restore(
          bytes,
          'backup password',
          rotateSshKeys: true,
          revokePeers: true,
        ),
        throwsStateError,
      );
      expect(service.hasRestorableData, isFalse);
      expect(await store.read('client_profile:server-1'), 'original profile');
      expect(db.preferencesBox.get('existing'), {'themeMode': 'dark'});
      expect(service.interruptedRestore?.rotateSshKeys, isTrue);
      expect(service.interruptedRestore?.revokePeers, isTrue);
      expect(await store.read('backup_restore_undo'), isNull);
    },
  );

  for (final duringRollback in [true, false]) {
    test(
      'repeats interrupted recovery cleanup (rollback=$duringRollback)',
      () async {
        final db = await database('recovery');
        final store = _FailingStore();
        await db.serversBox.put('partial', {'id': 'partial'});
        await store.write('client_profile:server-1', 'partial profile');
        await store.write(
          'backup_restore_undo',
          jsonEncode({'client_profile:server-1': null}),
        );
        await db.preferencesBox.put('backup_restore_journal', {
          'phase': 'writing',
          'rotateSshKeys': true,
          'revokePeers': true,
          'preferences': <dynamic>[],
        });
        store
          ..failRollback = duringRollback
          ..failCleanup = !duringRollback;
        await expectLater(
          BackupService(db, store).recoverInterruptedRestore(),
          throwsStateError,
        );
        final fresh = BackupService(db, store);
        await fresh.recoverInterruptedRestore();
        await fresh.recoverInterruptedRestore();
        expect(fresh.hasRestorableData, isFalse);
        expect(fresh.interruptedRestore?.rotateSshKeys, isTrue);
        expect(fresh.interruptedRestore?.revokePeers, isTrue);
        expect(await store.read('client_profile:server-1'), isNull);
        expect(await store.read('backup_restore_undo'), isNull);
      },
    );
  }
}
