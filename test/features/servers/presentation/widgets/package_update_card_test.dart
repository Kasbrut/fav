import 'package:fav/core/theme/app_theme.dart';
import 'package:fav/features/install/domain/ssh_client.dart';
import 'package:fav/features/servers/application/package_check.dart';
import 'package:fav/features/servers/data/package_simulation.dart';
import 'package:fav/features/servers/presentation/widgets/package_update_card.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../support/recording_ssh_client.dart';
import '../../../../support/server_fakes.dart';

void main() {
  final scope = packageScope(
    hardenedServerWithAppKey().copyWith(metadata: testMetadata()),
  )!;
  Future<void> open(
    WidgetTester tester,
    String? policy, {
    String name = 'wireguard',
    String result = 'CHANGED',
  }) async {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    if (policy != null) {
      final client = RecordingSshClient(
        onRun: (cmd) => SshCommandResult(
          stdout: cmd.contains('FAV_SIM')
              ? '$result\nFAV-SIM-END'
              : cmd.contains('dpkg-query')
              ? '$name\tinstalled\t1\n---FAV-PACKAGES-END---'
              : policy,
          stderr: '',
          exitCode: 0,
        ),
      );
      await c.read(packageCheckProvider(scope).notifier).check(client);
    }
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
          theme: lightTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ListView(children: [PackageUpdateCard(scope: scope)]),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('system preview is temporary and scrollable', (tester) async {
    await open(tester, null);
    final context = tester.element(find.byType(PackageUpdateCard));
    final result = showSystemPreview(context, (
      outcome: PackageSimulation.matched,
      changes: {
        for (var i = 0; i < 250; i++)
          'libexample-$i': (current: '1', candidate: '2'),
      },
    ));
    await tester.pumpAndSettle();
    expect(find.text('libexample-0'), findsOneWidget);
    expect(find.text('libexample-249'), findsNothing);
    await tester.tap(
      find.text(MaterialLocalizations.of(context).closeButtonLabel),
    );
    await tester.pumpAndSettle();
    await result;
    expect(find.text('libexample-0'), findsNothing);
  });

  testWidgets('shared packages warn even on an exact match', (tester) async {
    await open(
      tester,
      '100000 99999\nsudo 1 2 1\nFAV-APT-END',
      name: 'sudo',
      result: 'sudo 1 2',
    );
    expect(find.textContaining('No updates were applied'), findsOneWidget);
    expect(find.textContaining('Other services'), findsOneWidget);
  });
  for (final (marker, message) in [
    ('HELD', 'held at'),
    ('BUSY', 'manager busy'),
    ('CHANGED', 'differs from'),
  ]) {
    testWidgets('blocked simulation $marker keeps versions visible', (
      tester,
    ) async {
      await open(
        tester,
        '100000 99999\nwireguard 1 2 1\nFAV-APT-END',
        result: marker,
      );
      expect(find.textContaining(message), findsOneWidget);
      expect(find.textContaining('No updates were applied'), findsNothing);
      expect(find.textContaining('Newer candidates'), findsOneWidget);
    });
  }

  testWidgets('no SSH request on render', (tester) async {
    await open(tester, null);
    expect(find.textContaining('Refresh system info'), findsOneWidget);
    expect(find.textContaining('Last check'), findsNothing);
  });
  testWidgets('shows versions only after expansion', (tester) async {
    await open(tester, '100000 99999\nwireguard 1 2 1\nFAV-APT-END');
    expect(find.textContaining('Newer candidates · wireguard'), findsOneWidget);
    expect(find.text('1 → 2'), findsNothing);
    await tester.tap(find.text('Installed version → APT candidate'));
    await tester.pumpAndSettle();
    expect(find.text('1 → 2'), findsOneWidget);
    expect(find.text('Not installed'), findsWidgets);
  });
  for (final (stamp, status) in [
    ('0', 'APT refresh date unknown'),
    ('1', 'APT data over 24 hours old'),
    ('99999', 'No newer candidates in these indexes'),
  ]) {
    testWidgets('age indicator for $stamp', (tester) async {
      await open(tester, '100000 $stamp\nwireguard 1 1 0\nFAV-APT-END');
      expect(find.text(status), findsOneWidget);
      if (stamp != '99999') {
        expect(find.textContaining('No newer'), findsNothing);
      }
    });
  }
  testWidgets('APT failure never implies current packages', (tester) async {
    await open(tester, '');
    expect(find.text('Incomplete package data'), findsOneWidget);
    expect(find.textContaining('No newer'), findsNothing);
  });
}
