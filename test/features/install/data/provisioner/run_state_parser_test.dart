import 'dart:convert';
import 'dart:io';

import 'package:fav/features/install/data/provisioner/run_state_parser.dart';
import 'package:fav/features/install/data/scripts/asset_script_repository.dart';
import 'package:fav/features/install/domain/install_run.dart';
import 'package:fav/features/install/domain/install_step.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const parser = RunStateParser();

  String stateJson({
    Map<String, Map<String, String>> steps = const {},
    Object? error,
    List<String> warnings = const [],
  }) {
    return jsonEncode({
      'run_id': 'run-1',
      'started_at': '2026-05-18T10:30:00Z',
      'current_step': 'install_pkgs',
      'current_step_started_at': '2026-05-18T10:30:12Z',
      'steps': steps,
      'warnings': warnings,
      'error': error,
    });
  }

  test('Dart timeline, shell state and numbered modules stay in sync', () {
    // The orchestrator sees the staged layout. Check that every source
    // module maps to exactly one deployed name, even after asset moves.
    final numbered = RegExp(r'^\d\d_.*\.sh$');
    final files =
        kScriptManifest
            .where((path) => path.startsWith('modules/'))
            .map((path) => path.substring('modules/'.length))
            .where(numbered.hasMatch)
            .toList()
          ..sort();
    final sources = [
      for (final folder in ['modules', 'common/modules'])
        if (Directory('lib/assets/scripts/$folder').existsSync())
          ...Directory('lib/assets/scripts/$folder')
              .listSync()
              .map((file) => file.uri.pathSegments.last)
              .where(numbered.hasMatch),
    ];
    expect(sources, unorderedEquals(files));
    final expected = files.map((name) => name.substring(3, name.length - 3));
    final shell = File('lib/assets/scripts/lib/common.sh').readAsStringSync();
    final keys = shell
        .split('STEP_KEYS=(')
        .last
        .split(')')
        .first
        .trim()
        .split(RegExp(r'\s+'));
    expect(keys, orderedEquals(expected));
    expect(kRunStepKeys, orderedEquals(expected));
  });

  test('old state files remain complete without network_probe', () {
    final result = parser.tryParse(
      stateJson(
        steps: {
          for (final key in kRunStepKeys)
            if (key != 'network_probe') key: {'status': 'done'},
        },
      ),
    );
    expect(result!.status, RunStatus.success);
  });

  test('reports failures in each previously omitted module', () {
    for (final key in ['network_probe', 'deploy_user_keys', 'firewall_guard']) {
      final result = parser.tryParse(
        stateJson(
          steps: {
            key: {'status': 'error'},
          },
        ),
      );
      expect(result!.status, RunStatus.failed);
      expect(
        result.steps.singleWhere((step) => step.status == StepStatus.error).key,
        key,
      );
    }
  });

  group('RunStateParser.tryParse', () {
    test('parses a well-formed state file', () {
      final parsed = parser.tryParse(
        stateJson(
          steps: {
            'probe': {
              'status': 'done',
              'started_at': '2026-05-18T10:30:00Z',
              'ended_at': '2026-05-18T10:30:05Z',
            },
            'install_pkgs': {
              'status': 'running',
              'started_at': '2026-05-18T10:30:12Z',
            },
          },
        ),
      );
      expect(parsed, isNotNull);
      expect(parsed!.runId, 'run-1');
      expect(parsed.steps, hasLength(kRunStepKeys.length));
      expect(parsed.steps.first.key, 'probe');
      expect(parsed.steps.first.status, StepStatus.done);
      expect(parsed.steps[1].status, StepStatus.running);
      expect(parsed.steps[2].status, StepStatus.pending);
      expect(parsed.status, RunStatus.running);
    });

    test('returns null for empty or blank input', () {
      expect(parser.tryParse(''), isNull);
      expect(parser.tryParse('   '), isNull);
    });

    test('returns null for malformed JSON', () {
      expect(parser.tryParse('{not json'), isNull);
    });

    test('returns null for a truncated object', () {
      final full = stateJson();
      expect(parser.tryParse(full.substring(0, full.length ~/ 2)), isNull);
    });

    test('marks the run failed when the error field is set', () {
      final parsed = parser.tryParse(
        stateJson(
          error: 'step probe failed (exit 1)',
          steps: {
            'probe': {'status': 'error'},
          },
        ),
      );
      expect(parsed!.status, RunStatus.failed);
      expect(parsed.errorMessage, 'step probe failed (exit 1)');
    });

    test('marks the run failed when any step errored', () {
      final parsed = parser.tryParse(
        stateJson(
          steps: {
            'probe': {'status': 'error'},
          },
        ),
      );
      expect(parsed!.status, RunStatus.failed);
    });

    test('reports success when every step is done or skipped', () {
      final steps = {
        for (final key in kRunStepKeys)
          key: {'status': key == 'create_user' ? 'skipped' : 'done'},
      };
      final parsed = parser.tryParse(stateJson(steps: steps));
      expect(parsed!.status, RunStatus.success);
    });

    test('collects warnings', () {
      final parsed = parser.tryParse(
        stateJson(warnings: const ['low disk space']),
      );
      expect(parsed!.warnings, const ['low disk space']);
    });

    test('treats an unknown step status as pending', () {
      final parsed = parser.tryParse(
        stateJson(
          steps: {
            'probe': {'status': 'frobnicating'},
          },
        ),
      );
      expect(parsed!.steps.first.status, StepStatus.pending);
    });
  });
}
