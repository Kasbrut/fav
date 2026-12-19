import 'package:fav/core/diagnostics/diagnostic_event.dart';
import 'package:fav/core/errors/app_exception.dart';
import 'package:fav/core/utils/app_logger.dart';
import 'package:fav/features/settings/application/preferences_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// In-memory ring buffer of the last 3 [ErrorCode.id] values shown to the
/// user. Drives the "Recent error codes" line in the GitHub issue body
/// (`IssueUrlBuilder`). Starts empty on each launch, independently of the
/// longer diagnostic history stored in preferences.
class RecentErrorsNotifier extends Notifier<List<String>> {
  /// Capacity of the ring buffer.
  static const int maxEntries = 3;

  @override
  List<String> build() => const [];

  /// Updates the session immediately and stores only the code and timestamp.
  /// Each history deduplicates independently so a failed write can be retried.
  Future<void> record(ErrorCode code) async {
    try {
      DiagnosticEvent(
        DiagnosticKind.errorReported,
        code: code,
      ).record(ref.read(loggerProvider));
    } on Object {
      // Keep session reporting functional even if a logger fails.
    }
    final id = code.id;
    if (state.isEmpty || state.first != id) {
      state = [id, ...state.take(maxEntries - 1)];
    }
    try {
      await ref
          .read(preferencesControllerProvider.notifier)
          .recordError(id, DateTime.now());
    } on Object {
      // Recording diagnostics must never obscure the original failure.
      appLogger.w('Could not persist error history');
    }
  }
}

/// Provides the recent-errors ring buffer.
final NotifierProvider<RecentErrorsNotifier, List<String>>
recentErrorsProvider = NotifierProvider<RecentErrorsNotifier, List<String>>(
  RecentErrorsNotifier.new,
);
