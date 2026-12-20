import 'dart:io';

import 'package:fav/features/install/domain/package_snapshot.dart';
import 'package:fav/features/install/domain/ssh_client.dart';
import 'package:fav/features/servers/data/package_simulation.dart';
import 'package:fav/features/servers/data/package_updates.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/recording_ssh_client.dart';

PackageUpdates _updates({
  Duration? age = Duration.zero,
  Set<String> newer = const {'wireguard'},
  Map<String, String> candidates = const {'wireguard': '1:2.0', 'sudo': '3'},
}) => (
  installed: PackageSnapshot.parse({
    for (final n in installerPackages) n: null,
    'wireguard': '1:2.0~rc1',
    'sudo': '3',
  }, hardening: false)!,
  candidates: candidates,
  newer: newer,
  indexAge: age,
);

const _row = 'wireguard 1:2.0~rc1 1:2.0';
const _end = 'FAV-SIM-END';
RecordingSshClient _client(String output, {int exit = 0, String stderr = ''}) =>
    RecordingSshClient(
      onRun: (_) =>
          SshCommandResult(stdout: output, stderr: stderr, exitCode: exit),
    );

void main() {
  test('system preview is read only and accepts non-FAV packages', () async {
    final client = _client('libc6:arm64 2.3-1 2.3-2\n$_row\n$_end');
    final preview = await previewSystemUpdates(client);
    expect(preview.outcome, PackageSimulation.matched);
    expect(preview.changes['libc6:arm64']?.candidate, '2.3-2');
    expect(client.runCommands.single.split('\n').first, contains(' -  <<'));
    expect(client.uploads, isEmpty);
    expect(
      (await previewSystemUpdates(_client(_end))).outcome,
      PackageSimulation.none,
    );
    expect(
      (await previewSystemUpdates(_client('BUSY\n$_end'))).outcome,
      PackageSimulation.busy,
    );
  });

  test(
    'reject the entire system preview on malformed or partial output',
    () async {
      for (final output in [
        _row,
        '$_row\n$_row\n$_end',
        'CHANGED\n$_end',
        '$_row\nmalformed; 1 2\n$_end',
        'sudo 1 1\n$_end',
        'sudo 1 2\nRemv bad\n$_end',
      ]) {
        final result = await previewSystemUpdates(_client(output));
        expect(result.outcome, PackageSimulation.unavailable);
        expect(result.changes, isEmpty);
      }
    },
  );

  test('only complete fresh observations reach the package manager', () async {
    final client = _client('$_row\n$_end');
    for (final data in [
      _updates(age: null),
      _updates(age: const Duration(days: 2)),
      _updates(candidates: {'wireguard': '1:2.0'}),
      _updates(newer: {'unrelated'}),
      _updates(newer: {'fail2ban'}),
      _updates(newer: {'sudo'}),
      _updates(newer: {}),
    ]) {
      expect(
        await simulatePackageUpdates(client, data),
        isNot(PackageSimulation.matched),
      );
    }
    expect(client.runCommands, isEmpty);
    expect(
      await simulatePackageUpdates(client, _updates()),
      PackageSimulation.matched,
    );
    final command = client.runCommands.single;
    expect(command.split('\n').first, contains(' - wireguard '));
    expect(command, isNot(contains('1:2.0')));
    expect(command, contains('"/usr/bin/apt-get", "-s"'));
    expect(command, isNot(contains('sudo ')));
    expect(client.uploads, isEmpty);
  });

  test('no partial matches, extra operations or version drift', () async {
    for (final line in [
      '',
      '$_row\n$_row',
      '$_row\nother 1 2',
      'wireguard 1 1:2.0',
      'wireguard 1:2.0~rc1 1:2.1',
      'CHANGED',
    ]) {
      expect(
        await simulatePackageUpdates(_client('$line\n$_end'), _updates()),
        PackageSimulation.changed,
      );
    }
    for (final client in [
      _client(_row),
      _client('$_row\n$_end', exit: 1),
      _client('$_row\n$_end', stderr: 'warning'),
      RecordingSshClient(onRun: (_) => throw StateError('offline')),
    ]) {
      expect(
        await simulatePackageUpdates(client, _updates()),
        PackageSimulation.unavailable,
      );
    }
    expect(
      await simulatePackageUpdates(_client('HELD\n$_end'), _updates()),
      PackageSimulation.held,
    );
    expect(
      await simulatePackageUpdates(_client('BUSY\n$_end'), _updates()),
      PackageSimulation.busy,
    );
  });

  test(
    'resolver rejects removals, additions and mismatched configuration',
    () async {
      final client = _client('');
      await simulatePackageUpdates(client, _updates());
      final script = client.runCommands.single
          .split('\n')
          .skip(1)
          .join('\n')
          .split('\nFAV_SIM')
          .first;
      const inst = 'Inst wireguard [1:2.0~rc1] (1:2.0 mirror/suite [arm64])';
      const conf = 'Conf wireguard (1:2.0 mirror/suite [arm64])';
      // Exercise the real filter without invoking a local package manager.
      final parser = script.substring(
        script.indexOf('installed, configured ='),
      );
      for (final system in [false, true]) {
        for (final (output, expected) in [
          (
            '$inst [a:arm64 on b:arm64] [c:arm64]\n$conf',
            system ? _row : 'CHANGED',
          ),
          ('$inst\n$conf', _row),
          ('$inst\n$conf\nRemv foreign [1]', 'CHANGED'),
          ('$inst\n$conf\nInst foreign (1 repo [arm64])', 'CHANGED'),
          ('$inst\n$conf\n$conf', 'CHANGED'),
          ('$inst\nConf wireguard (3 repo [arm64])', 'CHANGED'),
          (inst, 'CHANGED'),
          ('', system ? _end : 'CHANGED'),
        ]) {
          final result = await Process.run('python3', [
            '-IBS',
            '-c',
            '''
import re,sys
def finish(reason):
    print(reason)
    sys.exit(0)
names=sys.argv[2:]
lines=sys.argv[1].splitlines()
$parser
''',
            output,
            if (!system) 'wireguard',
          ]);
          expect(result.exitCode, 0, reason: result.stderr.toString());
          expect(result.stdout.toString().split('\n').first, expected);
        }
      }
    },
    skip: Platform.isWindows,
  );
}
