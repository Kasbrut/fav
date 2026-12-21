import 'dart:io';

import 'package:fav/core/persistence/app_database.dart';
import 'package:fav/core/persistence/secure_store.dart';
import 'package:fav/core/theme/app_theme.dart';
import 'package:fav/features/settings/presentation/backup_restore_screen.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/in_memory_secure_store.dart';

void main() {
  late Directory tempDir;
  late AppDatabase database;
  late InMemorySecureStore secureStore;

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('backup_screen_test_');
    Hive.init(tempDir.path);
    Future<Box<Map<dynamic, dynamic>>> box(String name) =>
        Hive.openBox<Map<dynamic, dynamic>>(name);
    database = AppDatabase(
      serversBox: await box('servers'),
      runsBox: await box('runs'),
      scriptsBox: await box('scripts'),
      monitoringEventsBox: await box('monitoring'),
      peersBox: await box('peers'),
      preferencesBox: await box('preferences'),
    );
    secureStore = InMemorySecureStore();
  });

  tearDown(() async {
    await Hive.close();
    tempDir.deleteSync(recursive: true);
  });

  Future<void> pump(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(database),
          secureStoreProvider.overrideWithValue(secureStore),
        ],
        child: MaterialApp(
          theme: darkTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const BackupRestoreScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('lays out backup and restore actions on a phone', (tester) async {
    await pump(tester, const Size(390, 844));

    expect(find.text('Backup and restore'), findsOneWidget);
    expect(find.text('Create encrypted backup'), findsOneWidget);
    expect(find.text('Restore backup'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('remains constrained without overflow on a tablet', (
    tester,
  ) async {
    await pump(tester, const Size(1024, 768));

    expect(find.text('Create encrypted backup'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a populated installation explains why restore is disabled', (
    tester,
  ) async {
    await tester.runAsync(() => database.runsBox.put('existing', {}));
    await pump(tester, const Size(390, 844));
    final t = AppLocalizations.of(
      tester.element(find.byType(BackupRestoreScreen)),
    )!;
    expect(find.text(t.backupEmptyAppRequired), findsOneWidget);
    expect(find.text(t.backupRecoveryFailed), findsNothing);
    expect(
      tester.widget<OutlinedButton>(find.bySubtype<OutlinedButton>()).onPressed,
      isNull,
    );
  });

  testWidgets('recovery failure is distinct from an existing installation', (
    tester,
  ) async {
    await tester.runAsync(
      () => database.preferencesBox.put('backup_restore_journal', {
        'phase': 'writing',
      }),
    );
    await pump(tester, const Size(390, 844));
    final t = AppLocalizations.of(
      tester.element(find.byType(BackupRestoreScreen)),
    )!;
    expect(find.text(t.backupRecoveryFailed), findsOneWidget);
    expect(find.text(t.backupEmptyAppRequired), findsNothing);
    expect(
      tester.widget<OutlinedButton>(find.bySubtype<OutlinedButton>()).onPressed,
      isNull,
    );
  });

  testWidgets('a damaged pending server blocks both operations safely', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await database.serversBox.put('broken', {'invalid': true});
      await database.preferencesBox.put('pending_backup_restore', {
        'serverIds': ['broken'],
        'rotateSshKeys': true,
        'revokePeers': true,
      });
    });
    await pump(tester, const Size(390, 844));
    final t = AppLocalizations.of(
      tester.element(find.byType(BackupRestoreScreen)),
    )!;
    expect(find.text(t.backupRecoveryFailed), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.bySubtype<FilledButton>()).onPressed,
      isNull,
    );
    expect(
      tester.widget<OutlinedButton>(find.bySubtype<OutlinedButton>()).onPressed,
      isNull,
    );
    expect(database.preferencesBox.get('pending_backup_restore'), isNotNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('restore results use the locale active after verification', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await database.serversBox.put('s1', {
        'id': 's1',
        'label': 'Lab',
        'host': 'lab.example.invalid',
        'sshPort': 22,
        'username': 'admin',
        'createdAt': DateTime.utc(2026).toIso8601String(),
      });
      await database.preferencesBox.put('pending_backup_restore', {
        'serverIds': ['s1'],
        'rotateSshKeys': false,
        'revokePeers': false,
      });
    });
    final dispatcher = tester.platformDispatcher;
    addTearDown(dispatcher.clearLocalesTestValue);
    dispatcher.localesTestValue = const [Locale('en')];
    await pump(tester, const Size(420, 920));
    AppLocalizations strings() =>
        AppLocalizations.of(tester.element(find.byType(BackupRestoreScreen)))!;
    // The progress indicator keeps animating while either dialog is open.
    Future<void> pumpDialog() async {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }

    await tester.tap(find.text(strings().backupResumeAction));
    await pumpDialog();
    expect(find.text(strings().passwordPromptTitle), findsOneWidget);

    // Applying restored preferences can change the locale mid-verification.
    dispatcher.localesTestValue = const [Locale('it')];
    await pumpDialog();
    await tester.binding.handlePopRoute();
    await pumpDialog();
    expect(strings().localeName, 'it');
    expect(find.text(strings().backupServerPending('Lab')), findsOneWidget);
  });

  testWidgets(
    'missing server does not silently complete pending security work',
    (tester) async {
      await tester.runAsync(
        () => database.preferencesBox.put('pending_backup_restore', {
          'serverIds': ['missing-server'],
          'rotateSshKeys': true,
          'revokePeers': true,
        }),
      );
      await pump(tester, const Size(390, 844));
      final t = AppLocalizations.of(
        tester.element(find.byType(BackupRestoreScreen)),
      )!;
      expect(find.text(t.backupMissingServer), findsOneWidget);
      expect(find.text(t.backupRotateKeysTitle), findsOneWidget);
      expect(find.text(t.backupRevokePeersBody), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(
              find.ancestor(
                of: find.text(t.backupResumeAction),
                matching: find.bySubtype<FilledButton>(),
              ),
            )
            .onPressed,
        isNull,
      );
      expect(database.preferencesBox.get('pending_backup_restore'), isNotNull);
      expect(tester.takeException(), isNull);
    },
  );
}
