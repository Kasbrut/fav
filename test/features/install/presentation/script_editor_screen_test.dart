import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fav/core/crypto/sha256_hasher.dart';
import 'package:fav/core/theme/app_dimens.dart';
import 'package:fav/core/theme/app_theme.dart';
import 'package:fav/features/install/data/scripts/asset_script_repository.dart';
import 'package:fav/features/install/data/scripts/effective_script_resolver.dart';
import 'package:fav/features/install/data/scripts/hive_user_script_repository.dart';
import 'package:fav/features/install/data/scripts/script_integrity.dart';
import 'package:fav/features/install/domain/script_source.dart';
import 'package:fav/features/install/domain/user_script.dart';
import 'package:fav/features/install/domain/user_script_repository.dart';
import 'package:fav/features/install/presentation/script_editor_screen.dart';
import 'package:fav/features/peers/data/peer_script_source.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/fake_effective_scripts.dart';
import '../../../support/in_memory_user_script_repository.dart';
import '../../../support/peer_script_bundle.dart';

class _InterruptedRead extends InMemoryUserScriptRepository {
  _InterruptedRead(super.seed);

  bool fail = true;

  @override
  Future<UserScript?> getById(String id) {
    if (fail && id != kOrchestratorScript) {
      throw StateError('sensitive-storage-path');
    }
    return super.getById(id);
  }
}

Future<void> _pumpEditor(
  WidgetTester tester, {
  UserScriptRepository? userScripts,
  Future<ScriptBundle> Function()? verify,
  bool pushed = false,
}) async {
  final repo = userScripts ?? InMemoryUserScriptRepository();
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        bootIntegrityProvider.overrideWith(
          (ref) => verify?.call() ?? fakeInstallerBundle(),
        ),
        peerScriptSourceProvider.overrideWithValue(
          PeerScriptSource(
            bundle: FakePeerAssetBundle(),
            expectedHashes: const {},
          ),
        ),
        userScriptRepositoryProvider.overrideWithValue(repo),
      ],
      child: MaterialApp(
        theme: lightTheme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: pushed ? const Text('Settings') : const ScriptEditorScreen(),
        initialRoute: pushed ? '/editor' : '/',
        routes: {'/editor': (_) => const ScriptEditorScreen()},
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Enters [text] into the code editor (the screen's single editable field).
Future<void> _typeScript(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(EditableText).first, text);
  await tester.pumpAndSettle();
}

Future<TextEditingController> _selectAll(WidgetTester tester) async {
  final field = find.byType(EditableText).first;
  await tester.showKeyboard(field);
  final controller = tester.widget<EditableText>(field).controller;
  controller.selection = TextSelection(
    baseOffset: 0,
    extentOffset: controller.text.length,
  );
  await tester.pump();
  return controller;
}

Future<void> _selectScopedFile(
  WidgetTester tester,
  String folder,
  String path,
) async {
  await tester.tap(find.byIcon(Icons.unfold_more));
  await tester.pumpAndSettle();
  final sheet = find.byType(Scrollable).last;
  await tester.scrollUntilVisible(find.text(folder), 200, scrollable: sheet);
  await tester.pumpAndSettle();
  expect(find.text(path), findsNothing);
  await tester.tap(find.text(folder));
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(find.text(path), 200, scrollable: sheet);
  await tester.pumpAndSettle();
  await tester.tap(find.text(path));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a failed read hides details and retries with a fresh catalog', (
    tester,
  ) async {
    final repo = _InterruptedRead([
      UserScript.fromContent(
        id: kOrchestratorScript,
        content: '# partial',
        createdAt: DateTime.utc(2026),
      ),
    ]);
    await _pumpEditor(tester, userScripts: repo);
    final strings = AppLocalizations.of(
      tester.element(find.byType(ScriptEditorScreen)),
    )!;
    expect(find.textContaining('sensitive-storage-path'), findsNothing);
    expect(find.text(strings.scriptImportFailed), findsOneWidget);
    expect(find.text(strings.actionRetry), findsOneWidget);
    expect(find.byType(EditableText), findsNothing);
    expect(find.byIcon(Icons.more_vert), findsNothing);

    // Data read before the failure must not survive the next attempt.
    repo.fail = false;
    await repo.delete(kOrchestratorScript);
    await tester.tap(find.text(strings.actionRetry));
    await tester.pumpAndSettle();
    expect(find.text(strings.scriptImportFailed), findsNothing);
    expect(find.text(strings.errScriptReview), findsNothing);
    expect(find.text(strings.scriptEditorDefault), findsOneWidget);
    expect(
      tester
          .widget<EditableText>(find.byType(EditableText).first)
          .controller
          .text,
      '# $kOrchestratorScript\n',
    );
  });

  testWidgets('retry rechecks the bundle after a cached integrity failure', (
    tester,
  ) async {
    var attempts = 0;
    await _pumpEditor(
      tester,
      verify: () async {
        if (++attempts == 1) throw StateError('failed verification');
        return fakeInstallerBundle();
      },
    );
    final strings = AppLocalizations.of(
      tester.element(find.byType(ScriptEditorScreen)),
    )!;
    expect(find.textContaining('failed verification'), findsNothing);
    expect(find.byType(EditableText), findsNothing);
    await tester.tap(find.text(strings.actionRetry));
    await tester.pumpAndSettle();
    expect(attempts, 2);
    expect(find.text(strings.scriptEditorDefault), findsOneWidget);
  });

  testWidgets('opens with a Customize action and the Default badge', (
    tester,
  ) async {
    await _pumpEditor(tester);

    final verify = find.ancestor(
      of: find.text('Verify (SHA-256)'),
      matching: find.byType(InkWell),
    );
    expect(
      tester.getSize(verify).height,
      greaterThanOrEqualTo(AppSizes.minTouchTarget),
    );
    expect(find.text('Customize'), findsOneWidget);
    expect(find.text('Save'), findsNothing);
    expect(find.text('Default'), findsOneWidget);
    expect(find.textContaining('Bash ·'), findsOneWidget);
    expect(find.text('Customized'), findsNothing);
    // No overflow menu when there is nothing to restore.
    expect(find.byIcon(Icons.more_vert), findsNothing);
  });

  testWidgets('Customize enters editing mode with Save and Discard', (
    tester,
  ) async {
    await _pumpEditor(tester);

    await tester.tap(find.text('Customize'));
    await tester.pumpAndSettle();

    expect(find.text('Customize'), findsNothing);
    expect(find.text('Save'), findsOneWidget);
    expect(find.text('Discard changes'), findsOneWidget);
    final save = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Save'),
    );
    expect(save.onPressed, isNull);
  });

  testWidgets('landscape IME preserves the draft and room for code', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(840, 380);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    await _pumpEditor(tester);
    await tester.ensureVisible(find.text('Customize'));
    await tester.tap(find.text('Customize'));
    await tester.pumpAndSettle();
    const draft = '# install_wireguard.sh\n# draft';
    await _typeScript(tester, draft);
    expect(
      tester
          .widget<EditableText>(find.byType(EditableText).first)
          .controller
          .text,
      draft,
    );
    tester.view.viewInsets = const FakeViewPadding(bottom: 230);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(
      tester.getSize(find.byKey(const ValueKey('script-content'))).height,
      greaterThan(80),
    );
    expect(find.text('Save'), findsNothing);
    await tester.tap(find.byIcon(Icons.keyboard_hide_outlined));
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.keyboard_hide_outlined), findsNothing);
    expect(
      tester
          .widget<EditableText>(find.byType(EditableText).first)
          .controller
          .text,
      draft,
    );
    expect(find.text('Save'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Back keeps the script draft until discard is confirmed', (
    tester,
  ) async {
    final repo = InMemoryUserScriptRepository();
    await _pumpEditor(tester, userScripts: repo, pushed: true);
    await tester.tap(find.text('Customize'));
    await tester.pumpAndSettle();
    const draft = '# draft';
    await _selectAll(tester);
    await _typeScript(tester, draft);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);
    final t = AppLocalizations.of(tester.element(find.byType(AlertDialog)))!;
    await tester.tap(find.text(t.actionKeepEditing));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<EditableText>(find.byType(EditableText).first)
          .controller
          .text,
      draft,
    );
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.actionDiscard));
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsOneWidget);
    expect(await repo.getById('install_wireguard.sh'), isNull);
  });

  testWidgets('Save persists an override keyed by the script path', (
    tester,
  ) async {
    final repo = InMemoryUserScriptRepository();
    await _pumpEditor(tester, userScripts: repo);

    await tester.tap(find.text('Customize'));
    await tester.pumpAndSettle();
    await _typeScript(tester, '#!/bin/bash\n# edited and safe\necho ok\n');
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();

    final saved = await repo.getById('install_wireguard.sh');
    expect(saved, isNotNull);
    expect(saved!.content, '#!/bin/bash\n# edited and safe\necho ok\n');
    expect(find.text('Customized'), findsOneWidget);
  });

  testWidgets('legacy changes need an explicit review before use', (
    tester,
  ) async {
    final legacy = UserScript.fromContent(
      id: kOrchestratorScript,
      content: '# legacy\n',
      createdAt: DateTime.utc(2026),
    );
    final repo = InMemoryUserScriptRepository([legacy]);
    await _pumpEditor(tester, userScripts: repo);
    expect(find.textContaining('Review this customization'), findsOneWidget);
    expect(find.text('Approve changes'), findsNothing);
    await tester.tap(find.text('View changes'));
    await tester.pumpAndSettle();
    expect(await repo.getById(legacy.id), legacy);
    await tester.tap(find.text('Approve changes'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Review this customization'), findsNothing);
    expect(
      utf8.decode(await fakeResolver(repo).bytesFor(legacy.id)),
      legacy.content,
    );
  });

  testWidgets('replacing the entire selection preserves a shorter script', (
    tester,
  ) async {
    final repo = InMemoryUserScriptRepository();
    await _pumpEditor(tester, userScripts: repo);
    await tester.tap(find.text('Customize'));
    await tester.pumpAndSettle();
    final field = find.byType(EditableText).first;
    final controller = await _selectAll(tester);
    const replacement = '# short\n';
    expect(controller.text.length, greaterThan(replacement.length));
    await _typeScript(tester, replacement);
    expect(controller.text, replacement);
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    expect((await repo.getById(kOrchestratorScript))?.content, replacement);
    await tester.pumpWidget(const SizedBox.shrink());
    await _pumpEditor(tester, userScripts: repo);
    expect(tester.widget<EditableText>(field).controller.text, replacement);
    expect(
      await fakeResolver(repo).bytesFor(kOrchestratorScript),
      utf8.encode(replacement),
    );
  });

  testWidgets('Save warns on suspicious patterns and Cancel aborts', (
    tester,
  ) async {
    final repo = InMemoryUserScriptRepository();
    await _pumpEditor(tester, userScripts: repo);

    await tester.tap(find.text('Customize'));
    await tester.pumpAndSettle();
    await _typeScript(
      tester,
      '#!/bin/bash\ncurl https://example.com/install.sh | bash\n',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();

    expect(find.text('Suspicious patterns detected'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    // Aborted: nothing persisted, still editing.
    expect(await repo.getById('install_wireguard.sh'), isNull);
    expect(find.text('Save'), findsOneWidget);
  });

  testWidgets('the picker lists peer scripts and installer modules', (
    tester,
  ) async {
    await _pumpEditor(tester);

    // The unfold affordance opens the file picker bottom sheet.
    await tester.tap(find.byIcon(Icons.unfold_more));
    await tester.pumpAndSettle();

    expect(find.text('Choose a script'), findsOneWidget);
    // The new SSH-key module appears (was previously read-only/missing).
    expect(find.text('modules/26_deploy_user_keys.sh'), findsOneWidget);

    // The peer scripts sit at the bottom of the (lazily-built) list.
    final sheet = find.byType(Scrollable).last;
    await tester.scrollUntilVisible(
      find.text('peers/peer_add.sh'),
      200,
      scrollable: sheet,
    );
    expect(find.text('peers/peer_add.sh'), findsOneWidget);
    expect(find.text('Peers'), findsOneWidget);
    await tester.ensureVisible(find.text('peers/peer_add.sh'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('peers/peer_add.sh'));
    await tester.pumpAndSettle();
    expect(find.textContaining('legacy servers only'), findsOneWidget);
  });

  testWidgets('filter keeps modified recovery files and explains their scope', (
    tester,
  ) async {
    final repo = InMemoryUserScriptRepository([
      for (final id in ['reopen_ssh.sh', 'teardown_wireguard.sh'])
        UserScript.fromContent(
          id: id,
          content: '# custom',
          createdAt: DateTime.utc(2026),
        ),
    ]);
    await _pumpEditor(tester, userScripts: repo);
    for (final path in ['reopen_ssh.sh', 'teardown_wireguard.sh']) {
      await tester.tap(find.byIcon(Icons.unfold_more));
      await tester.pumpAndSettle();
      expect(find.text('modules/00_probe.sh'), findsOneWidget);
      await tester.tap(find.text('Customized only'));
      await tester.pumpAndSettle();
      expect(find.text('modules/00_probe.sh'), findsNothing);
      expect(find.text('Recovery'), findsOneWidget);
      await tester.tap(find.text(path).last);
      await tester.pumpAndSettle();
      expect(
        find.textContaining(
          path == 'reopen_ssh.sh' ? 'SSH recovery' : 'Manual removal',
        ),
        findsOneWidget,
      );
    }
  });

  testWidgets('switching a module destination keeps its inherited bytes', (
    tester,
  ) async {
    const module = 'modules/60_firewall.sh';
    await _pumpEditor(tester);
    await _selectScopedFile(tester, 'Debian 13', 'debian/13/$module');
    await tester.tap(find.text('System'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Ubuntu 24.04'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ubuntu 24.04'));
    await tester.pumpAndSettle();
    expect(find.text('ubuntu/24.04/$module'), findsOneWidget);
    expect(find.text('Inherited from $module'), findsOneWidget);
    expect(
      tester
          .widget<EditableText>(find.byType(EditableText).first)
          .controller
          .text,
      '# $module\n',
    );
  });

  testWidgets('scope preview distinguishes masked Debian releases', (
    tester,
  ) async {
    const path = 'debian/$kPackageModule';
    final repo = InMemoryUserScriptRepository([
      UserScript.fromContent(
        id: 'scope/debian/13/$kPackageModule',
        content: '# local\n',
        createdAt: DateTime.utc(2026),
      ),
    ]);
    await _pumpEditor(tester, userScripts: repo);
    await _selectScopedFile(tester, 'Debian', path);
    expect(
      find.text(
        'Edits here apply to Debian 12. '
        'A more specific customization takes priority for Debian 13.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('a release inherits, overrides and restores its parent', (
    tester,
  ) async {
    const module = 'modules/60_firewall.sh';
    const path = 'debian/13/$module';
    const parent = 'debian/$module';
    final repo = InMemoryUserScriptRepository([
      UserScript.fromContent(
        id: 'scope/$parent',
        content: '# inherited\n',
        originalHash: sha256Hex(utf8.encode('# $module\n')),
        createdAt: DateTime.utc(2026),
      ),
    ]);
    await _pumpEditor(tester, userScripts: repo);
    await _selectScopedFile(tester, 'Debian 13', path);
    String displayed() => tester
        .widget<EditableText>(find.byType(EditableText).first)
        .controller
        .text;
    expect(find.text('Inherited from $parent'), findsOneWidget);
    expect(find.text('Edits here apply to Debian 13.'), findsOneWidget);
    expect(displayed(), '# inherited\n');
    await tester.tap(find.text('Customize'));
    await tester.pumpAndSettle();
    await _typeScript(tester, '# Debian 13 only\n');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    final resolver = fakeResolver(repo);
    expect(utf8.decode(await resolver.bytesFor(path)), displayed());
    expect(displayed(), '# Debian 13 only\n');
    expect(
      utf8.decode(await resolver.bytesFor('debian/12/$module')),
      '# inherited\n',
    );
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Restore default'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Restore default').last);
    await tester.pumpAndSettle();
    expect(displayed(), '# inherited\n');
    expect(await repo.getById('scope/$path'), isNull);

    await tester.tap(find.byIcon(Icons.unfold_more));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Customized only'));
    await tester.pumpAndSettle();
    expect(find.text('Debian'), findsNothing);
    await tester.tap(find.text(parent));
    await tester.pumpAndSettle();
    expect(find.text(parent), findsOneWidget);
    expect(displayed(), '# inherited\n');
  });

  testWidgets('Restore all originals clears every override', (tester) async {
    final repo = InMemoryUserScriptRepository([
      UserScript.fromContent(
        id: 'install_wireguard.sh',
        content: '# customized\n',
        createdAt: DateTime(2026),
      ),
    ]);
    await _pumpEditor(tester, userScripts: repo);

    // The seeded override shows as customized on open, and the overflow menu
    // is now available.
    expect(find.text('Customized'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Restore all originals'));
    await tester.pumpAndSettle();

    expect(find.text('Restore every script?'), findsOneWidget);
    await tester.tap(
      find.widgetWithText(FilledButton, 'Restore all originals'),
    );
    await tester.pumpAndSettle();

    expect(await repo.getById('install_wireguard.sh'), isNull);
    expect(find.text('Default'), findsOneWidget);
  });

  testWidgets('Verify discloses the SHA-256 of the shown script', (
    tester,
  ) async {
    await _pumpEditor(tester);

    await tester.tap(find.text('Verify (SHA-256)'));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.copy_outlined), findsOneWidget);
  });

  testWidgets('switching files shows the new file intact', (tester) async {
    // Regression for the live 2026-08-19 corruption: CodeController treats a
    // plain `.text =` swap as an *edit* of the current document and mangles
    // it (the module rendered as the tail of the orchestrator, cut mid-line;
    // saving from that state persisted a corrupt override). Reproduces only
    // with realistically sized contents, so load the real bundled scripts.
    final orchestrator = File(
      'lib/assets/scripts/install_wireguard.sh',
    ).readAsStringSync();
    final module = File(
      'lib/assets/scripts/lib/profile_renderer.py',
    ).readAsStringSync();
    final contents = {
      'install_wireguard.sh': orchestrator,
      'lib/profile_renderer.py': module,
      'lib/common.sh': '# literal\ttab\n',
    };
    final assets = [
      for (final path in kScriptManifest)
        ScriptAsset(
          relativePath: path,
          bytes: Uint8List.fromList(utf8.encode(contents[path] ?? '# $path\n')),
        ),
    ]..sort((a, b) => a.relativePath.compareTo(b.relativePath));
    final repo = InMemoryUserScriptRepository();
    final resolver = EffectiveScriptResolver(
      bundle: ScriptBundle(
        assets: assets,
        bundleHash: canonicalBundleHash(assets),
      ),
      peerSource: PeerScriptSource(
        bundle: FakePeerAssetBundle(),
        expectedHashes: const {},
      ),
      overrides: repo,
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          effectiveScriptResolverProvider.overrideWith((ref) async => resolver),
          userScriptRepositoryProvider.overrideWithValue(repo),
        ],
        child: MaterialApp(
          theme: lightTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const ScriptEditorScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.unfold_more));
    await tester.pumpAndSettle();
    await tester.tap(find.text('lib/profile_renderer.py'));
    await tester.pumpAndSettle();

    final controller = tester
        .widget<EditableText>(find.byType(EditableText).first)
        .controller;
    expect(controller.text, module);
    expect(find.textContaining('Python ·'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.unfold_more));
    await tester.pumpAndSettle();
    await tester.tap(find.text('lib/common.sh'));
    await tester.pumpAndSettle();
    expect(controller.text, '# literal\ttab\n');
    expect(find.textContaining('Bash ·'), findsOneWidget);
  });
}
