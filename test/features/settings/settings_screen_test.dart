import 'dart:async';

import 'package:fav/core/theme/app_theme.dart';
import 'package:fav/features/settings/application/extended_diagnostic_provider.dart';
import 'package:fav/features/settings/application/preferences_controller.dart';
import 'package:fav/features/settings/data/device_auth_service.dart';
import 'package:fav/features/settings/domain/app_lock_timeout.dart';
import 'package:fav/features/settings/domain/app_theme_mode.dart';
import 'package:fav/features/settings/domain/user_preferences.dart';
import 'package:fav/features/settings/presentation/settings_screen.dart';
import 'package:fav/features/settings/presentation/widgets/about_section.dart';
import 'package:fav/features/settings/presentation/widgets/app_lock_section.dart';
import 'package:fav/features/settings/presentation/widgets/danger_zone_section.dart';
import 'package:fav/features/settings/presentation/widgets/diagnostic_export_section.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fake_device_auth_service.dart';
import '../../support/fake_preferences_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() {
    // Stub package_info_plus so AboutSection's FutureBuilder resolves
    // immediately instead of hanging on an unanswered plugin channel call.
    messenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/package_info'),
      (call) async {
        if (call.method == 'getAll') {
          return <String, dynamic>{
            'appName': 'FAV',
            'packageName': 'com.kasbrut.fav',
            'version': '1.0.0',
            'buildNumber': '1',
            'buildSignature': '',
            'installerStore': null,
          };
        }
        return null;
      },
    );
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/package_info'),
      null,
    );
  });

  Future<FakePreferencesRepository> pumpSettings(
    WidgetTester tester, {
    required FakeDeviceAuthService auth,
    DiagnosticFn? diagnostic,
    double scale = 1,
    Size size = const Size(800, 4000),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repo = FakePreferencesRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          preferencesRepositoryProvider.overrideWithValue(repo),
          deviceAuthServiceProvider.overrideWithValue(auth),
          if (diagnostic != null)
            extendedDiagnosticProvider.overrideWithValue(diagnostic),
        ],
        child: MaterialApp(
          theme: lightTheme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const SettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return repo;
  }

  Future<void> open(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  testWidgets('home groups destinations and defers detailed controls', (
    tester,
  ) async {
    final repo = await pumpSettings(tester, auth: FakeDeviceAuthService());
    expect(find.text('Automatic'), findsOneWidget);
    expect(find.text('Event log'), findsOneWidget);
    expect(find.byType(DangerZoneSection), findsOneWidget);
    expect(find.byType(AppLockSection), findsNothing);
    expect(find.byType(AboutSection), findsNothing);
    expect(find.byType(DiagnosticExportSection), findsNothing);
    await open(tester, 'Appearance');
    await open(tester, 'Dark');
    expect(repo.readSync().themeMode, AppThemeMode.dark);
    expect(find.text('Dark'), findsOneWidget);
    await open(tester, 'About');
    expect(find.byType(AboutSection), findsOneWidget);
    expect(find.text('1.0.0+1'), findsOneWidget);
    await open(tester, 'Privacy');
    expect(find.textContaining('telemetry'), findsOneWidget);
  });

  testWidgets('copies exactly the reviewed extended diagnostic on request', (
    tester,
  ) async {
    var builds = 0;
    String? copied;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String;
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await pumpSettings(
      tester,
      auth: FakeDeviceAuthService(),
      diagnostic: ({uiLocale}) async => 'snapshot-${++builds}',
    );
    expect(builds, 0);
    await open(tester, 'Extended diagnostics');
    expect(find.text('snapshot-1'), findsOneWidget);
    expect(copied, isNull);
    await open(tester, 'Copy diagnostic to clipboard');
    expect(copied, 'snapshot-1');
    expect(builds, 1);
  });

  testWidgets('app-lock switch is disabled without a device unlock', (
    tester,
  ) async {
    await pumpSettings(tester, auth: FakeDeviceAuthService(available: false));
    await open(tester, 'App lock');
    final tile = tester.widget<SwitchListTile>(find.byType(SwitchListTile));
    expect(tile.onChanged, isNull);
    expect(
      find.text('Set up a screen lock on this device to use the app lock'),
      findsOneWidget,
    );
  });

  testWidgets('toggling on requires a successful authentication', (
    tester,
  ) async {
    final auth = FakeDeviceAuthService();
    final repo = await pumpSettings(tester, auth: auth);
    await open(tester, 'App lock');
    await tester.tap(find.byType(SwitchListTile));
    await tester.pump();
    await tester.pump();
    expect(auth.authenticateCalls, 1);
    expect(repo.readSync().appLockEnabled, isTrue);
    final tile = tester.widget<SwitchListTile>(find.byType(SwitchListTile));
    expect(tile.value, isTrue);
  });

  testWidgets('lock delay persists and updates the home summary at 200%', (
    tester,
  ) async {
    final repo = await pumpSettings(
      tester,
      auth: FakeDeviceAuthService(),
      scale: 2,
      size: const Size(320, 640),
    );
    final t = AppLocalizations.of(tester.element(find.byType(SettingsScreen)))!;
    await tester.scrollUntilVisible(find.text(t.settingsAppLockTitle), 120);
    await open(tester, t.settingsAppLockTitle);
    await tester.scrollUntilVisible(find.byType(SwitchListTile), 120);
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text(t.settingsAppLockTimeout5m).hitTestable(),
      120,
    );
    await tester.pumpAndSettle();
    await open(tester, t.settingsAppLockTimeout5m);
    expect(repo.readSync().appLockTimeout, AppLockTimeout.fiveMinutes);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text(t.settingsAppLockTimeout5m), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('toggle does not move when authentication fails', (tester) async {
    final auth = FakeDeviceAuthService(outcome: DeviceAuthOutcome.failed);
    final repo = await pumpSettings(tester, auth: auth);
    await open(tester, 'App lock');
    await tester.tap(find.byType(SwitchListTile));
    await tester.pump();
    await tester.pump();
    expect(auth.authenticateCalls, 1);
    expect(repo.readSync().appLockEnabled, isFalse);
    final tile = tester.widget<SwitchListTile>(find.byType(SwitchListTile));
    expect(tile.value, isFalse);
  });

  testWidgets('disabling persists even if the section unmounts mid-prompt', (
    tester,
  ) async {
    // The gate's privacy shield unmounts the whole Settings screen while
    // the system prompt is up. The pending toggle must still complete —
    // otherwise the app lock can never be turned off (audit HIGH-1).
    tester.view.physicalSize = const Size(800, 4000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final auth = FakeDeviceAuthService();
    final hold = Completer<void>();
    auth.hold = hold.future;
    final repo = FakePreferencesRepository(
      UserPreferences.defaults.copyWith(appLockEnabled: true),
    );
    Widget shell(Widget home) => ProviderScope(
      overrides: [
        preferencesRepositoryProvider.overrideWithValue(repo),
        deviceAuthServiceProvider.overrideWithValue(auth),
      ],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: home,
      ),
    );

    await tester.pumpWidget(shell(const Scaffold(body: AppLockSection())));
    await tester.pump();
    await tester.pump();
    await tester.pump();
    await tester.tap(find.byType(SwitchListTile));
    await tester.pump();
    // Unmount the section while the prompt is pending (same ProviderScope
    // element, so the container survives — as it does under the gate).
    await tester.pumpWidget(shell(const SizedBox()));
    hold.complete();
    await tester.pump();
    await tester.pump();
    expect(auth.authenticateCalls, 1);
    expect(repo.readSync().appLockEnabled, isFalse);
  });
}
