import 'dart:convert';
import 'dart:io';

import 'package:fav/core/diagnostics/diagnostic_event.dart';
import 'package:fav/core/diagnostics/diagnostic_journal.dart';
import 'package:fav/core/errors/app_exception.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:logger/logger.dart';

import '../../support/in_memory_secure_store.dart';

void main() {
  late Directory folder;
  late InMemorySecureStore store;
  late DiagnosticJournal journal;
  late DateTime now;
  late Logger logger;

  Future<void> start() async {
    journal = DiagnosticJournal(clock: () => now, maxBytes: 768);
    await journal.open(store);
    logger = Logger(
      level: Level.all,
      filter: ProductionFilter(),
      printer: SimplePrinter(colors: false),
      output: journal,
    );
  }

  setUp(() async {
    now = DateTime.utc(2026, 12, 19);
    folder = Directory.systemTemp.createTempSync('fav-journal');
    Hive.init(folder.path);
    store = InMemorySecureStore();
    await start();
  });
  tearDown(() async {
    await logger.close();
    await Hive.close();
    folder.deleteSync(recursive: true);
  });

  test('only typed events survive encrypted restart', () async {
    logger
      ..i('password=synthetic-secret')
      ..e('installFailed ERR-RUN-02', error: StateError('remote host'));
    const event = DiagnosticEvent(
      DiagnosticKind.installFailed,
      code: ErrorCode.runStepFailed,
    );
    logger.e(event, error: StateError('not part of the record'));
    final saved = (await journal.read()).single;
    expect(saved.time, now);
    expect(saved.event.toMap(), event.toMap());
    final file = File(Hive.box<String>(diagnosticBoxName).path!);
    await logger.close();
    await Hive.close();
    final bytes = await file.readAsBytes();
    expect(bytes, isNotEmpty);
    expect(latin1.decode(bytes), isNot(contains('installFailed')));
    Hive.init(folder.path);
    await start();
    expect((await journal.read()).single.toMap(), saved.toMap());
  });

  test(
    'expiry and bounded retention remove oldest observations first',
    () async {
      for (var i = 0; i < 10; i++) {
        now = now.add(const Duration(seconds: 1));
        const DiagnosticEvent(DiagnosticKind.installPreparing).record(logger);
        await journal.read();
      }
      final rows = await journal.read();
      expect(rows, hasLength(3));
      expect(rows.first.time, now);
      expect(rows.last.time, now.subtract(const Duration(seconds: 2)));
      final box = Hive.box<String>(diagnosticBoxName);
      await box.flush();
      expect(File(box.path!).lengthSync(), lessThanOrEqualTo(768));
      now = now.add(DiagnosticJournal.retention);
      expect(await journal.read(), isEmpty);
      expect(box.isEmpty, isTrue);
    },
  );

  test('snapshot skips invalid and excess rows before queued clear', () async {
    final box = Hive.box<String>(diagnosticBoxName);
    String row(int seconds) => jsonEncode(
      DiagnosticRecord(
        now.subtract(Duration(seconds: seconds)),
        const DiagnosticEvent(DiagnosticKind.installRunning),
      ).toMap(),
    );
    // Exceed the three-record test capacity and cross multiple scan batches.
    await box.addAll([
      for (var i = 520; i >= 2; i--) row(i),
      'broken',
      row(1),
      row(-1),
      row(0),
    ]);
    final snapshot = journal.read();
    final cleared = journal.clear();
    expect((await snapshot).map((record) => jsonEncode(record.toMap())), [
      row(0),
      row(1),
      row(2),
    ]);
    await cleared;
    expect(await journal.read(), isEmpty);
    expect(journal.healthy, isTrue);
  });

  test('an erase waits for earlier writes but accepts new events', () async {
    const DiagnosticEvent(DiagnosticKind.installIdle).record(logger);
    final cleared = journal.clear();
    const DiagnosticEvent(DiagnosticKind.installRunning).record(logger);
    await cleared;
    expect(
      (await journal.read()).single.event.kind,
      DiagnosticKind.installRunning,
    );
    await journal.clear();
    expect(await journal.read(), isEmpty);
  });

  test('canonical remote steps survive a round trip', () {
    final fields = {
      ...DiagnosticRecord(
        now,
        const DiagnosticEvent(DiagnosticKind.remoteStepDone),
      ).toMap(),
      'step': 'install_pkgs',
    };
    expect(DiagnosticRecord.decode(jsonEncode(fields))!.toMap(), fields);
  });

  test('APT stores only canonical outcomes and phases', () async {
    const event = DiagnosticEvent(
      DiagnosticKind.aptUnknown,
      phase: AptPhase.apply,
    );
    event.record(logger);
    final valid = (await journal.read()).single.toMap();
    expect(valid, {
      'utc': now.toIso8601String(),
      'event': 'aptUnknown',
      'level': 'warning',
      'phase': 'apply',
    });
    final box = Hive.box<String>(diagnosticBoxName);
    await box.addAll([
      jsonEncode({...valid, 'phase': 'user@host'}),
      jsonEncode({...valid, 'request': 'secret'}),
      jsonEncode({...valid, 'phase': null}),
      jsonEncode({...valid, 'step': 'install_pkgs'}),
      jsonEncode({...valid, 'event': 'installWarning'}),
    ]);
    expect((await journal.read()).single.toMap(), valid);
  });

  test('untrusted rows are rejected rather than echoed to export', () async {
    final box = Hive.box<String>(diagnosticBoxName);
    final valid = DiagnosticRecord(
      now,
      const DiagnosticEvent(DiagnosticKind.installRunning),
    ).toMap();
    await box.addAll([
      'broken',
      jsonEncode({...valid, 'step': 'user@host'}),
      jsonEncode({...valid, 'secret': 'private'}),
      jsonEncode({...valid, 'code': 'private'}),
      jsonEncode({...valid, 'event': 'host'}),
      jsonEncode({...valid, 'level': 'private'}),
      jsonEncode({...valid, 'utc': '2027-01-01T00:00:00.000Z'}),
    ]);
    expect(await journal.read(), isEmpty);
    expect(box.isEmpty, isTrue);
  });

  test('unavailable storage is isolated from app operations', () async {
    await logger.close();
    await Hive.close();
    await store.write('db_encryption_key', 'invalid%%%');
    Hive.init(folder.path);
    await start();
    expect(journal.healthy, isFalse);
    const DiagnosticEvent(DiagnosticKind.installRunning).record(logger);
    await expectLater(journal.read(), throwsStateError);
  });
}
