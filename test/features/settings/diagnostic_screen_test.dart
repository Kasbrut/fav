import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:fav/core/diagnostics/diagnostic_event.dart';
import 'package:fav/core/diagnostics/diagnostic_journal.dart';
import 'package:fav/core/diagnostics/installer_step_key.dart';
import 'package:fav/core/errors/app_exception.dart';
import 'package:fav/core/theme/app_theme.dart';
import 'package:fav/features/settings/application/diagnostic_export.dart';
import 'package:fav/features/settings/presentation/diagnostic_screen.dart';
import 'package:fav/features/settings/presentation/widgets/diagnostic_entry.dart';
import 'package:fav/features/settings/presentation/widgets/diagnostic_preview.dart';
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
  Future<void> open(
    WidgetTester tester,
    _History history, {
    Future<bool> Function(DiagnosticExport)? save,
    Locale? locale,
    ThemeData? theme,
    double scale = 1,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          diagnosticJournalProvider.overrideWithValue(history),
          if (save != null) diagnosticSaveProvider.overrideWithValue(save),
        ],
        child: MaterialApp(
          theme: theme ?? lightTheme,
          locale: locale,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const DiagnosticScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'remote steps have a localized description and separate stable codes',
    (tester) async {
      final history = _History();
      history.rows
        ..clear()
        ..add(
          DiagnosticRecord(
            DateTime.now(),
            DiagnosticEvent(
              DiagnosticKind.remoteStepError,
              step: InstallerStepKey.parse('install_pkgs'),
            ),
          ),
        );
      await open(tester, history, locale: const Locale('it'));
      final t = AppLocalizations.of(
        tester.element(find.byType(DiagnosticScreen)),
      )!;
      expect(find.text(t.journalError), findsOneWidget);
      expect(
        find.text('${t.stepInstallPkgs} · ${t.stepStatusError}'),
        findsOneWidget,
      );
      expect(find.text('remoteStepError'), findsOneWidget);
      expect(find.text('install_pkgs'), findsOneWidget);
    },
  );

  for (final (locale, theme, size) in [
    ('de', darkTheme, const Size(320, 640)),
    ('uk', lightTheme, const Size(640, 320)),
  ]) {
    testWidgets('journal and exact preview wrap at 200% in $locale', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final history = _History();
      history.rows.insert(
        0,
        DiagnosticRecord(
          DateTime.now(),
          const DiagnosticEvent(
            DiagnosticKind.aptUnknown,
            phase: AptPhase.status,
          ),
        ),
      );
      await open(
        tester,
        history,
        theme: theme,
        locale: Locale(locale),
        scale: 2,
      );
      final t = AppLocalizations.of(
        tester.element(find.byType(DiagnosticScreen)),
      )!;
      final preview = find.text(t.journalPreview);
      await tester.ensureVisible(preview);
      await tester.pumpAndSettle();
      await tester.tap(preview);
      await tester.pumpAndSettle();
      expect(find.text(t.journalWarning), findsOneWidget);
      final exact = find.text(jsonEncode(history.rows.first.toMap()));
      final list = find
          .descendant(
            of: find.byType(DiagnosticPreview),
            matching: find.byType(Scrollable),
          )
          .first;
      final row = find.descendant(
        of: find.byType(DiagnosticPreview),
        matching: find.textContaining(t.aptUncertain),
      );
      await tester.scrollUntilVisible(row, 120, scrollable: list);
      await tester.pumpAndSettle();
      await tester.tapAt(tester.getTopLeft(row) + const Offset(8, 8));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(exact, 120, scrollable: list);
      await tester.pumpAndSettle();
      for (final finder in [
        find.textContaining(t.aptUncertain),
        find.text(t.journalCaution),
      ]) {
        expect(
          find.descendant(of: find.byType(DiagnosticPreview), matching: finder),
          findsOneWidget,
        );
      }
      expect(exact, findsOneWidget);
      expect(find.text(t.actionSave).hitTestable(), findsOneWidget);
      await tester.tap(find.text(t.actionCancel));
      await tester.pumpAndSettle();
      expect(find.byType(DiagnosticPreview), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('large snapshots build only visible rows and nearby entries', (
    tester,
  ) async {
    final history = _History();
    history.rows.addAll(List.filled(40000, history.rows.first));
    await open(tester, history);
    expect(find.byType(DiagnosticEntry).evaluate().length, lessThan(30));
    await tester.tap(find.text('Preview ZIP'));
    await tester.pumpAndSettle();
    expect(find.text('Preview ZIP (40002)'), findsOneWidget);
    expect(find.byType(DiagnosticEntry).evaluate().length, lessThan(30));
  });

  testWidgets('only confirmed, previewed lines enter the ZIP', (tester) async {
    DiagnosticExport? saved;
    final history = _History();
    final expected = jsonEncode(history.rows.first.toMap());
    await open(
      tester,
      history,
      save: (snapshot) async {
        saved = snapshot;
        return true;
      },
    );
    await tester.tap(find.text('Filters'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Warnings and errors'));
    await tester.pumpAndSettle();
    for (final action in ['Cancel', 'Save']) {
      await tester.tap(find.text('Preview ZIP'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(ExpansionTile).first);
      await tester.pumpAndSettle();
      expect(find.text(expected), findsOneWidget);
      expect(find.textContaining('installRunning'), findsNothing);
      expect(saved, isNull);
      await tester.tap(find.text(action));
      await tester.pumpAndSettle();
    }
    history.rows.clear();
    final file = ZipDecoder().decodeBytes(saved!.zip(), verify: true).single;
    expect(file.name, 'events-v1.jsonl');
    expect(utf8.decode(file.content), '$expected\n');
    expect(find.text('ZIP saved'), findsOneWidget);
  });

  testWidgets('operation, time and severity combine before preview', (
    tester,
  ) async {
    final history = _History();
    final now = DateTime.now();
    const warning = DiagnosticEvent(
      DiagnosticKind.aptBusy,
      phase: AptPhase.check,
    );
    final recent = DiagnosticRecord(now, warning);
    history.rows.insertAll(0, [
      recent,
      DiagnosticRecord(
        now,
        const DiagnosticEvent(
          DiagnosticKind.aptEmpty,
          phase: AptPhase.systemPreview,
        ),
      ),
      DiagnosticRecord(
        now,
        const DiagnosticEvent(
          DiagnosticKind.aptUnknown,
          phase: AptPhase.status,
        ),
      ),
      DiagnosticRecord(now.subtract(const Duration(hours: 2)), warning),
    ]);
    DiagnosticExport? saved;
    await open(
      tester,
      history,
      save: (snapshot) async {
        saved = snapshot;
        return true;
      },
    );
    Future<void> tap(String label) async {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    await tap('Filters');
    await tap('APT maintenance');
    expect(find.text('aptUnknown'), findsOneWidget);
    expect(find.text('aptBusy'), findsNothing);
    await tap('APT checks');
    expect(find.text('aptUnknown'), findsNothing);
    expect(find.text('aptEmpty'), findsOneWidget);
    await tap('Warnings and errors');
    await tap('24 h');
    expect(find.text('aptBusy'), findsNWidgets(2));
    await tap('1 h');
    expect(find.text('aptBusy'), findsOneWidget);
    await tap('Preview ZIP');
    await tester.tap(find.byType(ExpansionTile).first);
    await tester.pumpAndSettle();
    final expected = jsonEncode(recent.toMap());
    expect(find.text(expected), findsOneWidget);
    await tap('Save');
    expect(saved!.count, 1);
    expect(saved!.line(0), expected);
  });

  testWidgets('picker cancellation and write errors never claim success', (
    tester,
  ) async {
    var attempts = 0;
    await open(
      tester,
      _History(),
      save: (_) async {
        if (++attempts == 1) return false;
        throw StateError('sensitive path');
      },
    );
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.text('Preview ZIP'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('ZIP saved'), findsNothing);
      expect(find.textContaining('sensitive path'), findsNothing);
      expect(
        find.text('Unable to save ZIP'),
        i == 0 ? findsNothing : findsOneWidget,
      );
    }
  });

  testWidgets('filter, cancel, then erase even hidden events', (tester) async {
    final history = _History();
    await open(tester, history);
    expect(find.text('installRunning'), findsOneWidget);
    await tester.tap(find.text('Filters'));
    await tester.pumpAndSettle();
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
