import 'package:fav/core/theme/app_theme.dart';
import 'package:fav/features/servers/application/apt_transaction.dart';
import 'package:fav/features/servers/presentation/widgets/apt_maintenance_dialog.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../support/server_fakes.dart';

class _Transaction extends Fake implements AptTransaction {
  final calls = <String>[];
  static const plan = AptResult(
    AptState.ready,
    changes: {'sudo': (current: '1', candidate: '2')},
  );

  @override
  Future<AptResult> prepare(String? password) async {
    calls.add('prepare');
    return plan;
  }

  @override
  Future<AptResult> apply(AptResult reviewed, String? password) async {
    expect(identical(reviewed, plan), isTrue);
    calls.add('apply');
    return const AptResult(AptState.reboot);
  }

  @override
  Future<AptResult> latest(String? password) async {
    calls.add('status');
    return const AptResult(AptState.ready);
  }

  @override
  void detach() {}
}

void main() {
  Future<_Transaction> open(WidgetTester tester) async {
    final tx = _Transaction();
    final server = hardenedServerWithAppKey().copyWith(
      username: 'root',
      metadata: testMetadata(),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          aptTransactionProvider.overrideWithValue((_, system) {
            tx.calls.add(system ? 'system' : 'fav');
            return tx;
          }),
        ],
        child: MaterialApp(
          theme: lightTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => AptMaintenanceDialog(server: server),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return tx;
  }

  testWidgets('large text keeps review and cancel accessible on a phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final tx = await open(tester);
    await tester.ensureVisible(find.text('Prepare plan'));
    await tester.tap(find.text('Prepare plan'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('1 → 2'),
      120,
      scrollable: find.descendant(
        of: find.byType(ListView),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('1 → 2').hitTestable(), findsOneWidget);
    await tester.ensureVisible(find.text('Cancel'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(tx.calls, ['fav', 'prepare']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('review then cancel never installs, scoped by default', (
    tester,
  ) async {
    final tx = await open(tester);
    expect(tx.calls, isEmpty);
    await tester.tap(find.text('Prepare plan'));
    await tester.pumpAndSettle();
    expect(find.text('sudo'), findsOneWidget);
    expect(find.text('1 → 2'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(tx.calls, ['fav', 'prepare']);
  });

  testWidgets('whole system requires selection and a second confirmation', (
    tester,
  ) async {
    final tx = await open(tester);
    await tester.tap(find.text('Entire system'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Prepare plan'));
    await tester.pumpAndSettle();
    expect(tx.calls, ['system', 'prepare']);
    expect(find.text('Entire system · 1'), findsOneWidget);
    await tester.tap(find.text('Install updates'));
    await tester.pumpAndSettle();
    expect(tx.calls, ['system', 'prepare', 'apply']);
    expect(find.textContaining('manual reboot'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<RadioGroup<bool>>(find.byType(RadioGroup<bool>)).groupValue,
      isFalse,
    );
  });

  testWidgets('last operation cannot revive an earlier approval', (
    tester,
  ) async {
    final tx = await open(tester);
    await tester.tap(find.text('Last operation'));
    await tester.pumpAndSettle();
    expect(tx.calls, ['fav', 'status']);
    expect(find.text('Install updates'), findsNothing);
  });
}
