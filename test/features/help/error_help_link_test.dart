import 'package:fav/core/errors/app_exception.dart';
import 'package:fav/core/errors/error_messages.dart';
import 'package:fav/features/help/application/recent_errors_provider.dart';
import 'package:fav/features/help/presentation/error_help_link.dart';
import 'package:fav/features/settings/application/preferences_controller.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fake_preferences_repository.dart';

void main() {
  testWidgets('opening help for an older error does not record it again', (
    tester,
  ) async {
    const code = ErrorCode.authNoSudo;
    final repo = FakePreferencesRepository();
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => Scaffold(
            body: Consumer(
              builder: (context, ref, _) => TextButton(
                onPressed: () => showErrorSnackBar(context, ref, code),
                child: const Text('Report'),
              ),
            ),
          ),
        ),
        GoRoute(
          path: '/help/errors/:code',
          builder: (_, state) =>
              Scaffold(body: Text(state.pathParameters['code']!)),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [preferencesRepositoryProvider.overrideWithValue(repo)],
        child: MaterialApp.router(
          routerConfig: router,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final context = tester.element(find.text('Report'));
    final container = ProviderScope.containerOf(context, listen: false);
    final l10n = AppLocalizations.of(context)!;
    await tester.tap(find.text('Report'));
    await tester.pumpAndSettle();
    expect(find.text(localizedErrorMessage(l10n, code)), findsOneWidget);
    expect(container.read(recentErrorsProvider), [code.id]);
    await container
        .read(recentErrorsProvider.notifier)
        .record(ErrorCode.netNoInternet);
    await tester.tap(find.text(l10n.helpSnackBarAction));
    await tester.pumpAndSettle();
    expect(find.text(code.id), findsOneWidget);
    final expected = [ErrorCode.netNoInternet.id, code.id];
    expect(container.read(recentErrorsProvider), expected);
    expect(repo.readSync().recentErrors.map((e) => e.codeId), expected);
  });
}
