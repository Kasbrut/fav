import 'package:fav/core/errors/app_exception.dart';
import 'package:fav/core/utils/app_logger.dart';
import 'package:fav/features/help/application/recent_errors_provider.dart';
import 'package:fav/features/settings/application/preferences_controller.dart';
import 'package:fav/features/settings/domain/user_preferences.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:logger/logger.dart';

import '../../support/fake_preferences_repository.dart';

class _FailOnceRepository extends FakePreferencesRepository {
  bool fail = true;

  @override
  Future<void> write(UserPreferences prefs) async {
    if (fail) {
      fail = false;
      throw StateError('storage unavailable');
    }
    await super.write(prefs);
  }
}

void main() {
  ProviderContainer session(FakePreferencesRepository repository) {
    final container = ProviderContainer(
      overrides: [preferencesRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);
    return container;
  }

  test(
    'reported errors emit a stable diagnostic code for each occurrence',
    () async {
      final buffer = AppLogBuffer(capacity: 3);
      final logger = Logger(
        output: buffer,
        printer: SimplePrinter(colors: false),
      );
      addTearDown(logger.close);
      final container = ProviderContainer(
        overrides: [
          preferencesRepositoryProvider.overrideWithValue(
            FakePreferencesRepository(),
          ),
          loggerProvider.overrideWithValue(logger),
        ],
      );
      addTearDown(container.dispose);
      final reporter = container.read(recentErrorsProvider.notifier);
      await reporter.record(ErrorCode.authNoSudo);
      await reporter.record(ErrorCode.authNoSudo);
      expect(buffer.lines, hasLength(2));
      expect(
        buffer.lines,
        everyElement(endsWith('errorReported ${ErrorCode.authNoSudo.id}')),
      );
      expect(container.read(recentErrorsProvider), hasLength(1));
    },
  );

  test('each session starts empty even with previous history', () async {
    final repo = FakePreferencesRepository();
    final first = session(repo);
    await first
        .read(recentErrorsProvider.notifier)
        .record(ErrorCode.authNoSudo);
    expect(session(repo).read(recentErrorsProvider), isEmpty);
    expect(repo.readSync().recentErrors.single.codeId, ErrorCode.authNoSudo.id);
  });

  test(
    'overlapping reports preserve order and separate history limits',
    () async {
      final repo = FakePreferencesRepository();
      final container = session(repo);
      final reporter = container.read(recentErrorsProvider.notifier);
      final writes = [
        for (final code in [
          ErrorCode.connHostUnreachable,
          ErrorCode.authNoSudo,
          ErrorCode.hostKeyMismatch,
          ErrorCode.netNoInternet,
        ])
          reporter.record(code),
      ];
      expect(container.read(recentErrorsProvider), [
        'ERR-NET-01',
        'ERR-HOST-01',
        'ERR-AUTH-02',
      ]);
      await Future.wait(writes);
      final history = repo.readSync().recentErrors;
      expect(history.map((e) => e.codeId), [
        'ERR-NET-01',
        'ERR-HOST-01',
        'ERR-AUTH-02',
        'ERR-CONN-01',
      ]);
      expect(history.every((entry) => entry.timestamp.isUtc), isTrue);
      expect(history.first.toJson().keys, unorderedEquals(['ts', 'code']));
    },
  );

  test('both histories suppress consecutive duplicates', () async {
    final repo = FakePreferencesRepository();
    final container = session(repo);
    final reporter = container.read(recentErrorsProvider.notifier);
    await reporter.record(ErrorCode.connHostUnreachable);
    await reporter.record(ErrorCode.connHostUnreachable);
    expect(container.read(recentErrorsProvider), ['ERR-CONN-01']);
    expect(repo.readSync().recentErrors, hasLength(1));
  });

  test(
    'a failed write keeps session history and allows a later retry',
    () async {
      final repo = _FailOnceRepository();
      final container = session(repo);
      final reporter = container.read(recentErrorsProvider.notifier);
      await reporter.record(ErrorCode.authNoSudo);
      expect(repo.readSync().recentErrors, isEmpty);
      expect(container.read(recentErrorsProvider), ['ERR-AUTH-02']);
      await reporter.record(ErrorCode.authNoSudo);
      expect(repo.readSync().recentErrors.single.codeId, 'ERR-AUTH-02');
      expect(container.read(recentErrorsProvider), ['ERR-AUTH-02']);
    },
  );
}
