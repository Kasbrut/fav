import 'dart:convert';

import 'package:fav/features/install/application/ssh_auth_resolver.dart';
import 'package:fav/features/install/data/keys/ssh_key_repository.dart';
import 'package:fav/features/install/data/ssh/dart_ssh_client.dart';
import 'package:fav/features/install/domain/ssh_client.dart';
import 'package:fav/features/servers/application/apt_transaction.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/capturing_logger.dart';
import '../../../support/in_memory_secure_store.dart';
import '../../../support/recording_ssh_client.dart';
import '../../../support/server_fakes.dart';

SshCommandResult _reply(Object data) =>
    SshCommandResult(stdout: jsonEncode(data), stderr: '', exitCode: 0);

void main() {
  const req = {'system': false, 'id': 'id'};
  const valid = {
    'sudo': ['1', '2'],
  };
  test('deny malformed, unrelated, wrong scope and oversized plans', () {
    for (final plan in <Object>[
      {},
      {
        'sudo': ['1', '1'],
      },
      {
        'sudo': ['1', '2', '3'],
      },
      {
        'sudo': ['1', '2;true'],
      },
      {
        'foo': ['1', '2'],
      },
      {
        'sudo': [null, '2'],
      },
      {
        'sudo': ['1', '2' * 150],
      },
    ]) {
      expect(
        AptResult.parse(
          _reply({'state': 'ready', 'request': req, 'plan': plan}),
          id: 'id',
          system: false,
          allowed: {'sudo'},
        ).state,
        AptState.unknown,
      );
    }
    final result = _reply({'state': 'ready', 'request': req, 'plan': valid});
    expect(
      AptResult.parse(result, id: 'a', system: false, allowed: {'sudo'}).state,
      AptState.unknown,
    );
    expect(
      AptResult.parse(result, id: 'id', system: true, allowed: {'sudo'}).state,
      AptState.unknown,
    );
    expect(
      AptResult.parse(
        result,
        id: null,
        system: false,
        allowed: {'sudo'},
      ).changes,
      isEmpty,
    );
  });

  for (final drop in [false, true]) {
    test(
      'only the reviewed plan runs once, even on lost SSH ($drop)',
      () async {
        final calls = <String>[];
        late Map<String, dynamic> request;
        late AptResult reviewed;
        final client = RecordingSshClient(
          onRun: (command) {
            final payload = command.split(' ').last.replaceAll("'", '');
            final data =
                jsonDecode(utf8.decode(base64Decode(payload)))
                    as Map<String, dynamic>;
            final action = data['action'] as String;
            calls.add(action);
            if (action == 'prepare') {
              request = data;
              expect(data['system'], false);
              return _reply({
                'state': 'ready',
                'request': request,
                'plan': valid,
              });
            }
            if (action == 'apply') {
              expect(data['digest'], reviewed.digest);
              expect(data['id'], request['id']);
              if (drop) throw StateError('offline');
            }
            return _reply({'state': 'done', 'request': request, 'plan': valid});
          },
        );
        final server = testServer(username: 'admin').copyWith(
          metadata: testMetadata(),
          installation: hardenedServerWithAppKey().installation,
        );
        final logs = CapturingLogOutput();
        final logger = capturingLogger(logs);
        addTearDown(logger.close);
        final tx = AptTransaction(
          server,
          system: false,
          logger: logger,
          resolve: SshAuthResolver(
            SecureSshKeyRepository(InMemorySecureStore()),
          ),
          createClient: () => client,
          script: Future.syncValue('source'),
        );
        const password = 'never-logged';
        reviewed = await tx.prepare(password);
        expect(reviewed.changes['sudo']?.candidate, '2');
        expect(
          (await tx.apply(const AptResult(AptState.ready), password)).state,
          AptState.changed,
        );
        if (drop) {
          await expectLater(tx.apply(reviewed, password), throwsStateError);
        } else {
          expect((await tx.apply(reviewed, password)).state, AptState.done);
        }
        expect((await tx.apply(reviewed, password)).state, AptState.changed);
        expect(calls, ['prepare', 'apply', if (!drop) 'status']);
        expect(logs.lines, [
          '[I]  aptReady prepare',
          if (drop) '[W]  aptUnknown apply' else '[I]  aptDone apply',
        ]);
        expect((await tx.latest(password)).state, AptState.done);
        expect(logs.lines.last, '[I]  aptDone status');
        expect(client.connectCount, client.closeCount);
        for (final cmd in client.runCommands) {
          expect(cmd, isNot(contains(password)));
          expect(describeExec(cmd, _reply({})), contains('<APT maintenance>'));
        }
        expect(client.runStdins, everyElement('$password\n'));
      },
    );
  }
}
