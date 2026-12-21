import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:fav/core/diagnostics/diagnostic_journal.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Immutable allowlisted snapshot. Preview and export share the same encoder.
final class DiagnosticExport {
  /// Freeze the current filter results independently of later journal writes.
  DiagnosticExport(List<DiagnosticRecord> records)
    : _records = List.unmodifiable(records);

  final List<DiagnosticRecord> _records;

  /// Number of JSON lines in the archive.
  int get count => _records.length;

  /// Human-readable previews use the same immutable record as [line].
  DiagnosticRecord recordAt(int index) => _records[index];

  /// Exact line shown in the preview.
  String line(int index) => jsonEncode(recordAt(index).toMap());

  /// No filenames, timestamps or comments derived from the device or server.
  Uint8List zip() {
    final text = StringBuffer();
    for (var i = 0; i < count; i++) {
      text.writeln(line(i));
    }
    final file = ArchiveFile.string('events-v1.jsonl', text.toString())
      ..lastModTime = 946684800
      ..creationTime = 946684800;
    return ZipEncoder().encodeBytes(Archive()..addFile(file));
  }
}

Uint8List _encode(DiagnosticExport snapshot) => snapshot.zip();

/// Called only after preview confirmation. No app-managed temporary files.
final diagnosticSaveProvider =
    Provider<Future<bool> Function(DiagnosticExport)>(
      (ref) => (snapshot) async {
        final bytes = await compute(_encode, snapshot);
        final result = await FilePicker.saveFile(
          fileName: 'fav-diagnostics.zip',
          bytes: bytes,
        );
        return result != null;
      },
    );
