import 'package:fav/core/theme/app_theme.dart';
import 'package:fav/features/help/presentation/faq_screen.dart';
import 'package:fav/features/help/presentation/getting_started_screen.dart';
import 'package:fav/features/help/presentation/help_articles.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets('FAQ and last guide step fit a narrow screen in $locale', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 680);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      Future<void> show(Widget screen) async {
        await tester.pumpWidget(
          MaterialApp(
            locale: locale,
            theme: lightTheme,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: screen,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      final t = await AppLocalizations.delegate.load(locale);
      final faq = articleSections(
        await loadArticle('faq/faq', locale.languageCode),
      );
      await show(const FaqScreen(section: 1));
      expect(find.text(t.helpFaqSearchHint), findsOneWidget);
      expect(find.text(faq[1].title), findsOneWidget);
      await tester.enterText(find.byType(TextField), faq.last.title);
      await tester.pumpAndSettle();
      expect(find.text(faq[1].title), findsNothing);
      final result = find.descendant(
        of: find.byType(ExpansionTile),
        matching: find.text(faq.last.title),
      );
      await tester.ensureVisible(result);
      await tester.tap(result);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await show(const GettingStartedScreen(section: 4));
      expect(find.text('${t.helpStepLabel} 5 / 5'), findsOneWidget);
      expect(find.text(t.actionDone), findsOneWidget);
    });
  }
}
