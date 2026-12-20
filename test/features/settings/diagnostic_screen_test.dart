import 'package:fav/core/diagnostics/diagnostic_event.dart';
import 'package:fav/core/diagnostics/diagnostic_journal.dart';
import 'package:fav/core/errors/app_exception.dart';
import 'package:fav/features/settings/presentation/diagnostic_screen.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _History implements DiagnosticHistory {
  @override
  bool healthy = true;
  final rows = [
    DiagnosticRecord(
      DateTime.now(),
      const DiagnosticEvent(
        DiagnosticKind.errorReported,
        code: ErrorCode.authNoSudo,
      ),
    ),
    DiagnosticRecord(
      DateTime.now().subtract(const Duration(days: 2)),
      const DiagnosticEvent(DiagnosticKind.installRunning),
    ),
  ];
  @override
  Future<void> clear() async => rows.clear();
  @override
  Future<List<DiagnosticRecord>> read() async {
    if (!healthy) throw StateError('sensitive details');
    return rows.toList();
  }
}

void main() {
  Future<void> open(WidgetTester tester, _History history) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [diagnosticJournalProvider.overrideWithValue(history)],
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: DiagnosticScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('filter, cancel, then erase even hidden events', (tester) async {
    final history = _History();
    await open(tester, history);
    expect(find.text('installRunning'), findsOneWidget);
    for (final label in ['24 h', 'Warnings and errors']) {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(find.text('installRunning'), findsNothing);
      expect(find.textContaining(ErrorCode.authNoSudo.id), findsOneWidget);
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('24 h'));
    await tester.pumpAndSettle();
    for (final action in ['Cancel', 'Confirm']) {
      await tester.tap(find.byTooltip('Clear log'));
      await tester.pumpAndSettle();
      expect(history.rows, hasLength(2));
      await tester.tap(find.text(action));
      await tester.pumpAndSettle();
    }
    expect(history.rows, isEmpty);
    expect(find.text('No matching events'), findsOneWidget);
  });

  testWidgets('storage errors are generic and retryable', (tester) async {
    final history = _History()..healthy = false;
    await open(tester, history);
    expect(find.textContaining('sensitive'), findsNothing);
    history.healthy = true;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('installRunning'), findsOneWidget);
  });
}
