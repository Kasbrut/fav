import 'package:fav/core/theme/app_color_scheme.dart';
import 'package:fav/core/theme/app_colors.dart';
import 'package:fav/core/theme/app_component_themes.dart';
import 'package:fav/core/theme/app_semantic_colors.dart';
import 'package:fav/core/theme/app_text_theme.dart';
import 'package:material_ui/material_ui.dart';

/// Assembles a [ThemeData] from the design-system tokens.
ThemeData _buildTheme({
  required ColorScheme scheme,
  required Color canvas,
  required AppSemanticColors semantic,
}) {
  final theme = ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: canvas,
    textTheme: buildTextTheme().apply(
      bodyColor: scheme.onSurface,
      displayColor: scheme.onSurface,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
    ),
    inputDecorationTheme: buildInputDecorationTheme(scheme),
    filledButtonTheme: buildFilledButtonTheme(),
    floatingActionButtonTheme: buildFloatingActionButtonTheme(scheme),
    outlinedButtonTheme: buildOutlinedButtonTheme(scheme),
    textButtonTheme: buildTextButtonTheme(),
    navigationBarTheme: buildNavigationBarTheme(scheme),
    navigationRailTheme: buildNavigationRailTheme(scheme),
    scrollbarTheme: buildScrollbarTheme(scheme),
    switchTheme: buildSwitchTheme(scheme),
    dialogTheme: buildDialogTheme(scheme),
    dividerTheme: buildDividerTheme(scheme),
    snackBarTheme: buildSnackBarTheme(scheme),
    extensions: <ThemeExtension<dynamic>>[semantic],
  );
  return theme.copyWith(
    appBarTheme: buildAppBarTheme(scheme, theme.textTheme),
    cardTheme: buildCardTheme(scheme),
    listTileTheme: ListTileThemeData(
      iconColor: scheme.primary,
      titleTextStyle: theme.textTheme.titleMedium?.copyWith(
        color: scheme.onSurface,
      ),
      subtitleTextStyle: theme.textTheme.bodyMedium?.copyWith(
        color: scheme.onSurfaceVariant,
      ),
    ),
  );
}

/// Material 3 theme used when the system is in light mode.
final ThemeData lightTheme = _buildTheme(
  scheme: buildLightColorScheme(),
  canvas: AppColors.lightCanvas,
  semantic: AppSemanticColors.light,
);

/// Material 3 theme used when the system is in dark mode.
final ThemeData darkTheme = _buildTheme(
  scheme: buildDarkColorScheme(),
  canvas: AppColors.darkCanvas,
  semantic: AppSemanticColors.dark,
);
