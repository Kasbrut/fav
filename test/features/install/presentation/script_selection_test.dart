import 'package:fav/app.dart';
import 'package:fav/core/router/app_router.dart';
import 'package:fav/features/install/data/scripts/effective_script_resolver.dart';
import 'package:fav/features/install/data/scripts/hive_user_script_repository.dart';
import 'package:fav/features/install/presentation/script_editor_screen.dart';
import 'package:fav/features/settings/application/preferences_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/fake_effective_scripts.dart';
import '../../../support/fake_preferences_repository.dart';
import '../../../support/in_memory_user_script_repository.dart';

void main() {
  testWidgets('script selection menu works in the app overlay', (tester) async {
    final repo = InMemoryUserScriptRepository();
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => const ScriptEditorScreen()),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          routerProvider.overrideWithValue(router),
          preferencesRepositoryProvider.overrideWithValue(
            FakePreferencesRepository(),
          ),
          effectiveScriptResolverProvider.overrideWith(
            (ref) async => fakeResolver(repo),
          ),
          userScriptRepositoryProvider.overrideWithValue(repo),
        ],
        child: const WireguardProvisionerApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Customize'));
    await tester.pumpAndSettle();
    final field = find.byType(EditableText).first;
    final original = tester.widget<EditableText>(field).controller.text;
    expect(original, isNotEmpty);
    await tester.longPressAt(tester.getTopLeft(field) + const Offset(16, 10));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Select all'));
    await tester.pumpAndSettle();
    final controller = tester.widget<EditableText>(field).controller;
    expect(controller.selection.textInside(controller.text), original);
  });
}
