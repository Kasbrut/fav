import 'dart:convert';

import 'package:fav/core/errors/app_exception.dart';
import 'package:fav/features/install/data/scripts/asset_script_repository.dart';
import 'package:fav/features/install/data/scripts/editable_script_catalog.dart';
import 'package:fav/features/install/domain/user_script.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/fake_effective_scripts.dart';
import '../../../../support/in_memory_user_script_repository.dart';

void main() {
  UserScript override(String id, String content) => UserScript.fromContent(
    id: id,
    content: content,
    createdAt: DateTime(2026),
  );

  test('bytesFor returns the override when one exists', () async {
    final repo = InMemoryUserScriptRepository([
      override('modules/60_firewall.sh', '# custom firewall\n'),
    ]);
    final resolver = fakeResolver(repo);
    expect(
      utf8.decode(await resolver.bytesFor('modules/60_firewall.sh')),
      '# custom firewall\n',
    );
  });

  test('bytesFor falls back to the bundled original', () async {
    final resolver = fakeResolver(InMemoryUserScriptRepository());
    expect(
      utf8.decode(await resolver.bytesFor('modules/60_firewall.sh')),
      '# modules/60_firewall.sh\n',
    );
  });

  test('bytesFor resolves peer scripts via the peer source', () async {
    final resolver = fakeResolver(InMemoryUserScriptRepository());
    expect(
      utf8.decode(await resolver.bytesFor(kPeerAddScript)),
      '# peers/peer_add.sh\n',
    );
  });

  test('bytesFor honours a peer-script override', () async {
    final repo = InMemoryUserScriptRepository([
      override(kPeerRevokeScript, '# custom revoke\n'),
    ]);
    expect(
      utf8.decode(await fakeResolver(repo).bytesFor(kPeerRevokeScript)),
      '# custom revoke\n',
    );
  });

  test('bytesFor throws for an unknown path', () async {
    final resolver = fakeResolver(InMemoryUserScriptRepository());
    await expectLater(
      resolver.bytesFor('modules/does_not_exist.sh'),
      throwsA(
        isA<AppException>().having(
          (e) => e.code,
          'code',
          ErrorCode.scriptInvalid,
        ),
      ),
    );
  });

  test(
    'effectiveBundle hash equals the pristine hash with no overrides',
    () async {
      final resolver = fakeResolver(InMemoryUserScriptRepository());
      final effective = await resolver.effectiveBundle();
      expect(effective.bundleHash, resolver.pristineBundle.bundleHash);
    },
  );

  test(
    'effectiveBundle substitutes override bytes and changes the hash',
    () async {
      final repo = InMemoryUserScriptRepository([
        override('modules/60_firewall.sh', '# custom firewall\n'),
      ]);
      final resolver = fakeResolver(repo);
      final effective = await resolver.effectiveBundle();
      expect(effective.bundleHash, isNot(resolver.pristineBundle.bundleHash));
      final asset = effective.assets.firstWhere(
        (a) => a.relativePath == 'modules/60_firewall.sh',
      );
      expect(utf8.decode(asset.bytes), '# custom firewall\n');
    },
  );

  test('hasAnyOverride is false with no overrides', () async {
    final resolver = fakeResolver(InMemoryUserScriptRepository());
    expect(await resolver.hasAnyOverride(), isFalse);
  });

  test('hasAnyOverride ignores stale non-catalog (UUID) keys', () async {
    final repo = InMemoryUserScriptRepository([
      override('a-random-uuid-from-an-old-build', '# orphan\n'),
    ]);
    expect(await fakeResolver(repo).hasAnyOverride(), isFalse);
  });

  test('hasAnyOverride is true for a real catalog override', () async {
    final repo = InMemoryUserScriptRepository([
      override('install_wireguard.sh', '# custom\n'),
    ]);
    expect(await fakeResolver(repo).hasAnyOverride(), isTrue);
  });

  test('unknown rows survive repeated reads and never execute', () async {
    final repo = InMemoryUserScriptRepository([
      override('retired.sh', '# preserved'),
    ]);
    for (var i = 0; i < 2; i++) {
      final resolver = fakeResolver(repo);
      await expectLater(
        resolver.bytesFor('retired.sh'),
        throwsA(isA<AppException>()),
      );
      expect(
        (await resolver.effectiveBundle()).bundleHash,
        resolver.pristineBundle.bundleHash,
      );
      expect((await repo.getById('retired.sh'))?.content, '# preserved');
    }
  });

  test('moving a file preserves the original storage key', () {
    const moved = ScriptEntry('old.sh', path: 'common/new.sh');
    expect(indexScriptIds([moved]), {'common/new.sh': 'old.sh'});
    expect(
      () => indexScriptIds([moved, const ScriptEntry('old.sh')]),
      throwsStateError,
    );
    expect(
      () => indexScriptIds([moved, const ScriptEntry('common/new.sh')]),
      throwsStateError,
    );
  });

  test('every editor selection matches the effective upload', () async {
    final repo = InMemoryUserScriptRepository([
      for (final entry in editableScripts)
        override(entry.id, '# custom ${entry.id}'),
    ]);
    final resolver = fakeResolver(repo);
    final bundle = await resolver.effectiveBundle();
    for (final entry in editableScripts) {
      final bytes = await resolver.bytesFor(entry.path);
      expect(utf8.decode(bytes), '# custom ${entry.id}');
      if (!isPeerScriptPath(entry.path)) {
        expect(
          bundle.assets.singleWhere((a) => a.relativePath == entry.path).bytes,
          bytes,
        );
      }
    }
  });
}
