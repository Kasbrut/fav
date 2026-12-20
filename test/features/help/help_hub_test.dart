import 'package:fav/features/help/presentation/help_hub_screen.dart';
import 'package:fav/features/help/presentation/widgets/help_category_tile.dart';
import 'package:fav/features/help/presentation/widgets/help_featured_card.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrap(Widget child) {
  return MaterialApp.router(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    routerConfig: GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(path: '/', builder: (_, _) => child),
        GoRoute(
          path: '/help/getting-started',
          builder: (_, _) => const Scaffold(),
        ),
        GoRoute(path: '/help/glossary', builder: (_, _) => const Scaffold()),
        GoRoute(path: '/help/errors', builder: (_, _) => const Scaffold()),
        GoRoute(path: '/help/firewall', builder: (_, _) => const Scaffold()),
        GoRoute(path: '/help/faq', builder: (_, _) => const Scaffold()),
        GoRoute(path: '/help/resources', builder: (_, _) => const Scaffold()),
        GoRoute(
          path: '/help/report-issue',
          builder: (_, _) => const Scaffold(),
        ),
        GoRoute(path: '/help/donate', builder: (_, _) => const Scaffold()),
      ],
    ),
  );
}

void main() {
  testWidgets('shows featured, category and coffee cards', (tester) async {
    // Use a tall viewport so all list items are rendered without scrolling.
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_wrap(const HelpHubScreen()));
    await tester.pumpAndSettle();
    expect(find.byType(HelpFeaturedCard), findsOneWidget);
    expect(find.byType(HelpCategoryTile), findsNWidgets(7));
    expect(find.byIcon(Icons.favorite_border), findsOneWidget);
    // A heading merged into the guide moves its accessibility target over
    // unrelated categories lower on the screen.
    expect(find.bySemanticsLabel('Get involved'), findsOneWidget);
    final node = tester.getSemantics(find.byType(HelpFeaturedCard));
    expect(node.label, contains('5-step guide'));
    expect(
      node.rect.height,
      lessThanOrEqualTo(
        tester.getSize(find.byType(HelpFeaturedCard)).height + 1,
      ),
    );
  });
  testWidgets('narrow search supports large text and clearing an empty query', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 680);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _wrap(
        const MediaQuery(
          data: MediaQueryData(
            size: Size(320, 680),
            textScaler: TextScaler.linear(2),
          ),
          child: HelpHubScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final field = find.byType(TextField);
    await tester.enterText(field, 'xyz-nothing');
    await tester.pumpAndSettle();
    expect(find.textContaining('No results'), findsOneWidget);
    await tester.enterText(field, '');
    await tester.pumpAndSettle();
    expect(find.byType(HelpFeaturedCard), findsOneWidget);
  });
}
