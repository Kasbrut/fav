import 'package:fav/core/theme/app_dimens.dart';
import 'package:fav/core/theme/app_theme.dart';
import 'package:fav/features/settings/application/backup_service.dart';
import 'package:fav/features/settings/presentation/widgets/restore_review_dialog.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  RestoreOptions? result;

  Future<AppLocalizations> open(
    WidgetTester tester, {
    String language = 'en',
    int servers = 1,
    Size size = const Size(360, 800),
    double scale = 1,
    PendingRestore? interrupted,
    bool dark = false,
  }) async {
    result = null;
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        locale: Locale(language),
        theme: dark ? darkTheme : lightTheme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                result = await showDialog<RestoreOptions>(
                  context: context,
                  barrierDismissible: false,
                  builder: (context) => RestoreReviewDialog(
                    summary: BackupSummary(
                      createdAt: DateTime(2026, 12, 14, 14, 30),
                      serverCount: servers,
                      peerCount: 0,
                    ),
                    interrupted: interrupted,
                  ),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    return AppLocalizations.of(
      tester.element(find.byType(RestoreReviewDialog)),
    )!;
  }

  Future<void> tap(WidgetTester tester, String label) async {
    final target = find.text(label).last;
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  testWidgets('empty peer snapshot still needs two localized confirmations', (
    tester,
  ) async {
    final t = await open(tester, language: 'it', dark: true);
    expect(find.text(t.backupRestoreSummary(1, 0)), findsOneWidget);
    expect(find.text(t.backupRemotePeersUnknown), findsOneWidget);
    expect(find.text(t.backupMultiDeviceWarning), findsNothing);
    await tap(tester, t.backupSingleDevice);
    expect(find.text(t.backupMultiDeviceWarning), findsOneWidget);
    await tap(tester, t.backupRotateKeysTitle);
    await tap(tester, t.backupRevokePeersTitle);
    expect(find.text(t.backupRevokeConfirmBody), findsOneWidget);
    await tap(tester, t.actionContinue);
    expect(find.text(t.backupRevokeFinalBody('REVOCA')), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'REVOKE');
    await tester.pump();
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, t.backupRevokeAction),
          )
          .onPressed,
      isNull,
    );
    await tester.enterText(find.byType(TextField), 'REVOCA');
    await tester.pump();
    await tap(tester, t.backupRevokeAction);
    expect(result, isNull);
    await tap(tester, t.backupRestoreAndRevoke);
    expect(result, (rotateSshKeys: true, revokePeers: true));
  });

  testWidgets('cancelling either confirmation leaves revocation off', (
    tester,
  ) async {
    final t = await open(tester, size: const Size(1024, 800));
    expect(
      tester.getSize(find.byType(SingleChildScrollView)).width,
      lessThanOrEqualTo(AppSizes.dialogMaxWidth),
    );
    await tap(tester, t.backupRevokePeersTitle);
    await tap(tester, t.actionCancel);
    expect(
      tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
      isFalse,
    );
    await tap(tester, t.backupRevokePeersTitle);
    await tap(tester, t.actionContinue);
    await tap(tester, t.actionCancel);
    await tap(tester, t.backupRestoreAction);
    expect(result, (rotateSshKeys: false, revokePeers: false));
  });

  testWidgets('retry keeps choices but requires consent for the opened file', (
    tester,
  ) async {
    final t = await open(
      tester,
      interrupted: const PendingRestore(
        serverIds: [],
        rotateSshKeys: true,
        revokePeers: true,
      ),
    );
    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
      isTrue,
    );
    expect(
      tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
      isTrue,
    );
    await tap(tester, t.backupRestoreAndRevoke);
    expect(find.text(t.backupRevokeConfirmBody), findsOneWidget);
    await tap(tester, t.actionCancel);
    await tap(tester, t.backupRevokePeersTitle);
    await tap(tester, t.backupRestoreAction);
    expect(result, (rotateSshKeys: true, revokePeers: false));
  });

  for (final dark in [true, false]) {
    testWidgets('accessible labels and touch targets (dark: $dark)', (
      tester,
    ) async {
      final t = await open(tester, size: const Size(500, 1400), dark: dark);
      expect(
        find.bySemanticsLabel(RegExp(RegExp.escape(t.backupRotateKeysTitle))),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel(t.backupRevokePeersTitle), findsOneWidget);
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    });
  }

  testWidgets('no online options for a file without servers', (tester) async {
    final t = await open(tester, servers: 0);
    expect(find.text(t.backupRemotePeersUnknown), findsNothing);
    expect(find.byType(CheckboxListTile), findsNothing);
    await tap(tester, t.actionCancel);
    expect(find.byType(RestoreReviewDialog), findsNothing);
    expect(result, isNull);
  });

  testWidgets('large type, landscape and keyboard keep actions reachable', (
    tester,
  ) async {
    final t = await open(
      tester,
      size: const Size(320, 620),
      scale: 2,
      language: 'de',
    );
    await tap(tester, t.backupRevokePeersTitle);
    await tap(tester, t.actionContinue);
    tester.view.physicalSize = const Size(620, 320);
    tester.view.viewInsets = const FakeViewPadding(bottom: 190);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), t.backupRevokeWord);
    await tester.pump();
    await tap(tester, t.backupRevokeAction);
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    await tap(tester, t.backupRestoreAndRevoke);
    expect(result, (rotateSshKeys: false, revokePeers: true));
  });
}
