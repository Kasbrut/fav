import 'package:fav/core/diagnostics/diagnostic_event.dart';
import 'package:fav/core/errors/app_exception.dart';
import 'package:fav/core/utils/app_logger.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logger/logger.dart';

void main() {
  test('diagnostics expose only predefined fields and stable codes', () {
    for (final kind in DiagnosticKind.values) {
      final event = DiagnosticEvent(
        kind,
        phase: kind.isApt ? AptPhase.prepare : null,
      );
      expect(event.toMap(), {
        'event': kind.name,
        'level': kind.level.name,
        if (kind.isApt) 'phase': 'prepare',
      });
    }
    const event = DiagnosticEvent(
      DiagnosticKind.installFailed,
      code: ErrorCode.sysTargetUnverified,
    );
    expect(event.toMap(), {
      'event': 'installFailed',
      'level': 'error',
      'code': 'ERR-SYS-03',
    });
  });

  test('typed events use the existing bounded in-memory output', () {
    final buffer = AppLogBuffer(capacity: 2);
    final logger = Logger(
      filter: ProductionFilter(),
      level: Level.all,
      output: buffer,
      printer: SimplePrinter(colors: false),
    );
    addTearDown(logger.close);
    const DiagnosticEvent(DiagnosticKind.installRunning).record(logger);
    const DiagnosticEvent(DiagnosticKind.packageResultMissing).record(logger);
    const DiagnosticEvent(
      DiagnosticKind.installFailed,
      code: ErrorCode.runStepFailed,
    ).record(logger);
    expect(buffer.lines, hasLength(2));
    expect(buffer.lines.first, endsWith('WARNING packageResultMissing'));
    expect(buffer.lines.last, endsWith('ERROR installFailed ERR-RUN-02'));
    buffer.clear();
    expect(buffer.lines, isEmpty);
  });
}
