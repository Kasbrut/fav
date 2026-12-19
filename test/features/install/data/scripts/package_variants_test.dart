import 'dart:convert';

import 'package:fav/core/crypto/sha256_hasher.dart';
import 'package:fav/core/errors/app_exception.dart';
import 'package:fav/features/install/data/provisioner/debian_provisioner.dart';
import 'package:fav/features/install/data/scripts/asset_script_repository.dart';
import 'package:fav/features/install/data/scripts/editable_script_catalog.dart';
import 'package:fav/features/install/domain/advanced_options.dart';
import 'package:fav/features/install/domain/run_paths.dart';
import 'package:fav/features/install/domain/ssh_client.dart';
import 'package:fav/features/install/domain/user_script.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/fake_effective_scripts.dart';
import '../../../../support/in_memory_user_script_repository.dart';
import '../../../../support/recording_ssh_client.dart';

void main() {
  UserScript custom(String path, {bool stale = false}) =>
      UserScript.fromContent(
        id: scriptIdsByPath[path]!,
        content: '# custom $path',
        originalHash: stale
            ? null
            : sha256Hex(utf8.encode('# $kPackageModule\n')),
        createdAt: DateTime.utc(2026),
      );

  const distro = 'debian/$kPackageModule';
  const exact = 'debian/13/$kPackageModule';
  test('scope preview matches actual selection across all overrides', () async {
    final scopes = [
      kPackageModule,
      ...scopeParents.keys.where((path) => path.endsWith('/$kPackageModule')),
    ];
    for (var mask = 0; mask < 1 << scopes.length; mask++) {
      final saved = {
        for (var i = 0; i < scopes.length; i++)
          if ((mask & (1 << i)) != 0) scopes[i],
      };
      for (final path in scopes) {
        final impact = scriptEditImpact(path, saved.contains)!;
        final resolver = fakeResolver(
          InMemoryUserScriptRepository([
            for (final scope in {...saved, path}) custom(scope),
          ]),
        );
        final targets = scriptEditImpact(
          kPackageModule,
          (_) => false,
        )!.affected;
        for (final target in targets) {
          final leaf = scriptForTarget(kPackageModule, target);
          final actual = utf8.decode(await resolver.bytesFor(leaf));
          final selected = actual == '# custom $path';
          expect(impact.affected.contains(target), selected);
          expect(
            impact.excluded.contains(target),
            !selected && scriptCandidates(leaf).contains(path),
          );
        }
      }
    }
    expect(scriptEditImpact(kReopenSshScript, (_) => true), isNull);
  });

  for (final (target, expected) in [
    ((id: 'debian', version: '12'), distro),
    ((id: 'debian', version: '13'), exact),
    ((id: 'ubuntu', version: '24.04'), kPackageModule),
    ((id: 'ubuntu', version: '26.04'), kPackageModule),
  ]) {
    test(
      'preview matches the only package module uploaded for $target',
      () async {
        final resolver = fakeResolver(
          InMemoryUserScriptRepository([
            custom(kPackageModule),
            custom(distro),
            custom(exact),
          ]),
        );
        final preview = await resolver.bytesFor(
          scriptForTarget(kPackageModule, target),
        );
        expect(utf8.decode(preview), '# custom $expected');
        final client = RecordingSshClient(
          onRun: (cmd) => SshCommandResult(
            stdout: cmd.contains("stat -c '%a'") ? '600\n' : '',
            stderr: '',
            exitCode: 0,
          ),
        );
        const paths = RunPaths('scope-test');
        final bundle = await resolver.effectiveBundle(target: target);
        await DebianProvisioner(
          client: client,
          paths: paths,
          bundle: bundle,
        ).start(
          options: const AdvancedOptions(),
          installationId: 'install-1',
          operationId: 'operation-1',
          ipv6UlaSubnet: 'fd12:3456:789a::/64',
        );
        final upload = client.uploads.singleWhere(
          (file) => file.remotePath.endsWith('10_install_pkgs.sh'),
        );
        expect(upload.remotePath, '${paths.runDir}/$kPackageModule');
        expect(upload.data, preview);
        expect(bundle.bundleHash, canonicalBundleHash(bundle.assets));
      },
    );
  }

  test('unreviewed variants block only the selected target', () async {
    final resolver = fakeResolver(
      InMemoryUserScriptRepository([
        custom(distro),
        custom(exact, stale: true),
      ]),
    );
    const target = (id: 'debian', version: '13');
    final review = throwsA(
      isA<AppException>().having((e) => e.code, 'code', ErrorCode.scriptReview),
    );
    await expectLater(resolver.bytesFor(exact), review);
    await expectLater(resolver.effectiveBundle(target: target), review);
    expect(
      utf8.decode(await resolver.bytesFor('debian/12/$kPackageModule')),
      '# custom $distro',
    );
    expect(
      (await resolver.effectiveBundle(
        target: (id: 'ubuntu', version: '24.04'),
      )).bundleHash,
      resolver.pristineBundle.bundleHash,
    );
  });
}
