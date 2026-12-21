import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fav/core/diagnostics/diagnostic_event.dart';
import 'package:fav/core/diagnostics/installer_step_key.dart';
import 'package:fav/core/errors/app_exception.dart';
import 'package:fav/core/persistence/app_database.dart';
import 'package:fav/core/persistence/secure_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:logger/logger.dart';

/// Separate from all boxes included in a FAV backup.
const diagnosticBoxName = 'diagnostics_v1';

/// A local observation. Only this canonical form can be displayed or exported.
final class DiagnosticRecord {
  /// Creates a record with a UTC timestamp.
  DiagnosticRecord(DateTime time, this.event) : time = time.toUtc();

  /// Time the application recorded this event.
  final DateTime time;

  /// Allowlisted action, level and optional error code.
  final DiagnosticEvent event;

  /// Serialize from validated fields, never from a stored JSON fragment.
  Map<String, String> toMap() => {
    'utc': time.toIso8601String(),
    ...event.toMap(),
  };

  /// Unknown fields, malformed values and noncanonical rows are discarded.
  static DiagnosticRecord? decode(String? raw) {
    if (raw == null || raw.length > 192) return null;
    try {
      final data = jsonDecode(raw);
      if (data is! Map<String, dynamic>) return null;
      final time = DateTime.tryParse(data['utc'] as String);
      if (time == null || !time.isUtc) return null;
      final kind = DiagnosticKind.values.byName(data['event'] as String);
      final phase = kind.isApt
          ? AptPhase.values.byName(data['phase'] as String)
          : null;
      if (kind.isApt &&
          (data.containsKey('step') || data.containsKey('code'))) {
        return null;
      }
      final code = data['code'] == null
          ? null
          : ErrorCode.values.firstWhere((e) => e.id == data['code']);
      final step = data['step'] == null
          ? null
          : InstallerStepKey.parse(data['step'] as String);
      final record = DiagnosticRecord(
        time,
        DiagnosticEvent(kind, code: code, step: step, phase: phase),
      );
      return jsonEncode(record.toMap()) == raw ? record : null;
    } on Object {
      return null;
    }
  }
}

/// Settings can inspect or erase the journal, never append arbitrary events.
abstract interface class DiagnosticHistory {
  /// Whether recent writes have been successful.
  bool get healthy;

  /// Load a snapshot, newest first.
  Future<List<DiagnosticRecord>> read();

  /// Erase all stored events.
  Future<void> clear();
}

/// Serializes writes, expiry and erasure in the same queue. Optional logging
/// must never fail an app operation or recurse into the application logger.
final class DiagnosticJournal extends LogOutput implements DiagnosticHistory {
  /// A smaller [maxBytes] or an injected clock can be used in tests.
  DiagnosticJournal({
    DateTime Function()? clock,
    this.maxBytes = 10 * 1024 * 1024,
  }) : assert(maxBytes >= 256, 'Reserve at least one encrypted row'),
       _clock = clock ?? DateTime.now;

  /// Maximum age, including while the application stays open.
  static const retention = Duration(days: 7);

  /// Bound on the encrypted box. Reserve space per row for Hive and AES.
  final int maxBytes;
  final DateTime Function() _clock;
  Box<String>? _box;
  Timer? _timer;
  Future<void> _tail = Future.value();
  int _pending = 0;
  bool _degraded = false;

  /// False if the optional database could not open or a write was dropped.
  @override
  bool get healthy => _box?.isOpen == true && !_degraded;

  Future<T> _serial<T>(Future<T> Function() task) {
    final work = _tail.then((_) => task());
    _tail = work.then<void>(
      (_) {},
      onError: (Object _) {
        _degraded = true;
      },
    );
    return work;
  }

  /// Initialize only after the primary encrypted database is ready.
  Future<void> open(SecureStore store) async {
    try {
      final key = await resolveDbEncryptionKey(store);
      final box = await Hive.openBox<String>(
        diagnosticBoxName,
        encryptionCipher: HiveAesCipher(key),
      );
      await _prune(box, scan: true);
      _box = box;
      _timer?.cancel();
      _timer = Timer.periodic(const Duration(minutes: 15), (_) {
        unawaited(_serial(() => _prune(box)));
      });
    } on Object {
      _degraded = true;
    }
  }

  /// Free text, printer output, exception details and stack traces never enter
  /// the persistence queue. Discard excess work if the disk stalls.
  @override
  void output(OutputEvent event) {
    final message = event.origin.message;
    final box = _box;
    if (message is! DiagnosticEvent || box == null || !box.isOpen) return;
    if (_pending >= 256) {
      _degraded = true;
      return;
    }
    final row = jsonEncode(DiagnosticRecord(_clock(), message).toMap());
    _pending++;
    unawaited(
      _serial(() async {
        try {
          await _prune(box, reserve: 1);
          await box.add(row);
        } finally {
          _pending--;
        }
      }),
    );
  }

  Future<void> _prune(
    Box<String> box, {
    bool scan = false,
    int reserve = 0,
    List<DiagnosticRecord>? snapshot,
  }) async {
    final now = _clock().toUtc();
    final cutoff = now.subtract(retention);
    final stale = <dynamic>[];
    var visited = 0;
    for (final key in box.keys) {
      final entry = DiagnosticRecord.decode(box.get(key));
      if (entry == null ||
          !entry.time.isAfter(cutoff) ||
          entry.time.isAfter(now)) {
        stale.add(key);
      } else {
        if (!scan) break;
        snapshot?.add(entry);
      }
      // Yield to UI events without releasing the journal's serial queue.
      if (++visited % 256 == 0) {
        await Future<void>.delayed(Duration.zero);
      }
    }
    if (stale.isNotEmpty) await box.deleteAll(stale);
    // Canonical records are ASCII and <=192 bytes. Leave at least 64 bytes
    // per entry for framing, IV and padding. Trim in batches at capacity.
    final capacity = maxBytes ~/ 256;
    if (box.length + reserve > capacity) {
      final count = box.length + reserve - capacity + capacity ~/ 20;
      await box.deleteAll(box.keys.take(count).toList());
      snapshot?.removeRange(0, count);
    }
    final path = box.path;
    if (stale.isNotEmpty ||
        (path != null &&
            await File(path).length() + reserve * 256 > maxBytes)) {
      await box.compact();
    }
  }

  /// Snapshot in reverse chronological order, after all pending writes.
  @override
  Future<List<DiagnosticRecord>> read() => _serial(() async {
    final box = _box;
    if (box == null || !box.isOpen) throw StateError('Journal unavailable');
    final snapshot = <DiagnosticRecord>[];
    await _prune(box, scan: true, snapshot: snapshot);
    return snapshot.reversed.toList();
  });

  /// Delete only diagnostics. The application's server and run data survive.
  @override
  Future<void> clear() => _serial(() async {
    final box = _box;
    if (box == null || !box.isOpen) throw StateError('Journal unavailable');
    await box.clear();
    _degraded = false;
  });

  /// Stop accepting writes and drain accepted ones before a full device wipe.
  @override
  Future<void> destroy() async {
    _timer?.cancel();
    _box = null;
    await _tail;
  }
}

/// Process-wide sink for the application logger.
final diagnosticJournal = DiagnosticJournal();

/// Override for widget tests.
final diagnosticJournalProvider = Provider<DiagnosticHistory>(
  (ref) => diagnosticJournal,
);
