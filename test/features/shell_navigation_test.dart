import 'dart:async';

import 'package:fav/app.dart';
import 'package:fav/core/diagnostics/diagnostic_journal.dart';
import 'package:fav/core/router/app_router.dart';
import 'package:fav/core/widgets/responsive_app_bar.dart';
import 'package:fav/features/install/data/ssh/host_key_store.dart';
import 'package:fav/features/servers/data/hive_server_repository.dart';
import 'package:fav/features/settings/application/preferences_controller.dart';
import 'package:fav/features/settings/presentation/diagnostic_screen.dart';
import 'package:fav/features/settings/presentation/settings_screen.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_preferences_repository.dart';
import '../support/in_memory_secure_store.dart';
import '../support/server_fakes.dart';

/// Widget tests for the bottom-navigation shell and the stub tab screens.
void main() {
  // Do not share asset futures across independent fake async test zones.
  setUp(() {
    for (final stem in ['getting_started', 'faq']) {
      rootBundle.evict('lib/assets/help/$stem/$stem.en.md');
    }
  });

  Future<AppLocalizations> loadEn() {
    return AppLocalizations.delegate.load(const Locale('en'));
  }

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          diagnosticJournalProvider.overrideWithValue(DiagnosticJournal()),
          serverRepositoryProvider.overrideWithValue(FakeServerRepository()),
          hostKeyStoreProvider.overrideWithValue(
            HostKeyStore(InMemorySecureStore()),
          ),
          preferencesRepositoryProvider.overrideWithValue(
            FakePreferencesRepository(),
          ),
        ],
        child: const WireguardProvisionerApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('search routes a normalized code to the matching report draft', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final t = await loadEn();
    await pumpApp(tester);
    await tester.tap(find.text(t.navHelp));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'err auth 02');
    await tester.pumpAndSettle();
    expect(find.text('ERR-AUTH-02'), findsOneWidget);
    expect(find.text('ERR-AUTH-01'), findsNothing);
    await tester.tap(find.text('ERR-AUTH-02'));
    await tester.pumpAndSettle();
    expect(find.text(t.helpTroubleshootingHowToFix), findsOneWidget);
    final report = find.text(t.helpHubReportIssue);
    await tester.dragUntilVisible(
      report,
      find.byType(ListView).last,
      const Offset(0, -200),
    );
    await tester.ensureVisible(report);
    await tester.pumpAndSettle();
    await tester.tap(report);
    await tester.pumpAndSettle();
    expect(find.text(t.helpReportWhatDoing), findsOneWidget);
    expect(find.text('ERR-AUTH-02'), findsOneWidget);
  });

  testWidgets('guide search links open the requested localized step', (
    tester,
  ) async {
    final t = await loadEn();
    await pumpApp(tester);
    GoRouter.of(
      tester.element(find.byType(NavigationRail)),
    ).go('/help/getting-started?section=3');
    await tester.pumpAndSettle();
    expect(find.text('${t.helpStepLabel} 4 / 5'), findsOneWidget);
    await tester.tap(find.text(t.actionContinue));
    await tester.pumpAndSettle();
    expect(find.text('${t.helpStepLabel} 5 / 5'), findsOneWidget);
    await tester.tap(find.text(t.actionDone));
    await tester.pumpAndSettle();
    expect(find.text(t.helpQuickGuide), findsOneWidget);
  });

  testWidgets('the adaptive navigation switches between the tabs', (
    tester,
  ) async {
    final l10n = await loadEn();
    await pumpApp(tester);

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.text(l10n.serverListTitle), findsOneWidget);

    await tester.tap(find.text(l10n.navSettings));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text(l10n.settingsFullName),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text(l10n.settingsFullName), findsOneWidget);

    await tester.tap(find.text(l10n.navHelp));
    await tester.pumpAndSettle();
    expect(find.text(l10n.helpHubQuickStartTitle), findsOneWidget);

    await tester.tap(find.text(l10n.navServers));
    await tester.pumpAndSettle();
    expect(find.text(l10n.serverListTitle), findsOneWidget);
  });

  testWidgets('closing the event log returns to the error and its source', (
    tester,
  ) async {
    final t = await loadEn();
    await pumpApp(tester);
    final router = GoRouter.of(tester.element(find.byType(NavigationRail)));
    unawaited(router.push<void>(troubleshootingDetailPath('ERR-AUTH-02')));
    await tester.pumpAndSettle();
    final log = find.text(t.journalTitle);
    await tester.scrollUntilVisible(
      log,
      180,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(log);
    await tester.pumpAndSettle();
    expect(find.byType(DiagnosticScreen), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('ERR-AUTH-02'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text(t.serverListTitle), findsOneWidget);
  });

  testWidgets('wide short windows keep all destinations reachable', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(840, 380);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    await pumpApp(tester);
    final context = tester.element(find.byType(NavigationRail));
    GoRouter.of(context).go(settingsLanguageRoute);
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 230);
    await tester.pumpAndSettle();
    final help = find.descendant(
      of: find.byType(NavigationRail),
      matching: find.byIcon(Icons.help_outline),
    );
    await tester.ensureVisible(help);
    await tester.pumpAndSettle();
    expect(help.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('compact layouts use bottom navigation', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await pumpApp(tester);

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
  });

  testWidgets('settings subroutes retain the adaptive shell and header', (
    tester,
  ) async {
    await pumpApp(tester);

    final context = tester.element(find.byType(NavigationRail));
    GoRouter.of(context).go(settingsLanguageRoute);
    await tester.pumpAndSettle();

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(ResponsiveAppBar), findsOneWidget);
  });

  for (final width in [390.0, 840.0]) {
    testWidgets('returning to Settings leaves the journal at width $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final l10n = await loadEn();
      await pumpApp(tester);
      Future<void> select(String label) async {
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
      }

      await select(l10n.navSettings);
      final router = GoRouter.of(tester.element(find.byType(SettingsScreen)));
      for (final switchTab in [true, false]) {
        await tester.scrollUntilVisible(
          find.text(l10n.journalTitle),
          250,
          scrollable: find
              .descendant(
                of: find.byType(SettingsScreen),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.tap(find.text(l10n.journalTitle));
        await tester.pumpAndSettle();
        expect(find.byType(DiagnosticScreen), findsOneWidget);
        if (switchTab) {
          await select(l10n.navServers);
          expect(find.text(l10n.serverListTitle), findsOneWidget);
        }
        await select(l10n.navSettings);
        expect(find.byType(SettingsScreen), findsOneWidget);
        expect(find.byType(DiagnosticScreen), findsNothing);
        expect(router.canPop(), isFalse);
      }
    });
  }

  test('editor and backup are protected from tab switches', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final config = container.read(routerProvider).configuration;
    for (final path in [settingsBackupRoute, settingsScriptsRoute]) {
      final match = config.findMatch(Uri.parse(path));
      expect(match.last.route.parentNavigatorKey, config.navigatorKey);
    }
  });
}
