import 'package:material_ui/material_ui.dart';

/// Raw colour palette for the adaptive FAV interface.
///
/// These constants are the single source of truth fed into the theme
/// builders. Widgets must never reference them directly — they read the
/// resolved tokens from `Theme.of(context)` and the `AppSemanticColors`
/// extension instead.
abstract final class AppColors {
  // --- Light theme --------------------------------------------------------

  /// Light: app background shown behind cards and sheets.
  static const Color lightCanvas = Color(0xFFF6F6FB);

  /// Light: raised surface colour for cards, sheets and dialogs.
  static const Color lightSurface = Color(0xFFFFFFFF);

  /// Light: alternate surface used for inset/filled areas.
  static const Color lightSurfaceMuted = Color(0xFFEFF0F8);

  /// Light: neutral surface used for plain badges and chips.
  static const Color lightNeutralSurface = Color(0xFFEFF0F8);

  /// Light: default hairline border colour.
  static const Color lightBorder = Color(0xFFD1D2E0);

  /// Light: subtler border used for dividers.
  static const Color lightBorderSubtle = Color(0xFFE4E5EF);

  /// Light: primary text colour.
  static const Color lightTextPrimary = Color(0xFF1A1B29);

  /// Light: muted/secondary text colour.
  static const Color lightTextMuted = Color(0xFF5D6074);

  /// Light: brand accent colour, taken from the app logo's violet.
  static const Color lightAccent = Color(0xFF6443D6);

  /// Light: stronger accent used for pressed/hover states.
  static const Color lightAccentStrong = Color(0xFF5235B2);

  /// Light: success foreground colour.
  static const Color lightSuccess = Color(0xFF146F61);

  /// Light: success surface colour for badges and banners.
  static const Color lightSuccessSurface = Color(0xFFDAF6EF);

  /// Light: danger/error foreground colour.
  static const Color lightDanger = Color(0xFFB52A47);

  /// Light: danger/error surface colour.
  static const Color lightDangerSurface = Color(0xFFFFE7EC);

  /// Light: warning foreground colour.
  static const Color lightWarning = Color(0xFF8F5010);

  /// Light: warning surface colour.
  static const Color lightWarningSurface = Color(0xFFFFF0DC);

  /// Light: warning border colour.
  static const Color lightWarningBorder = Color(0xFFC87D24);

  /// Light: informational foreground colour.
  static const Color lightInfo = Color(0xFF5342A2);

  /// Light: informational surface colour.
  static const Color lightInfoSurface = Color(0xFFEDE8FF);

  /// Light: background of monospace code blocks.
  static const Color lightCodeBackground = Color(0xFFEFF0F8);

  // --- Dark theme ---------------------------------------------------------

  /// Dark: app background shown behind cards and sheets.
  static const Color darkCanvas = Color(0xFF101117);

  /// Dark: raised surface colour for cards, sheets and dialogs.
  static const Color darkSurface = Color(0xFF1B1D27);

  /// Dark: alternate surface used for inset/filled areas.
  static const Color darkSurfaceMuted = Color(0xFF262936);

  /// Dark: neutral surface used for plain badges and chips.
  static const Color darkNeutralSurface = Color(0xFF262936);

  /// Dark: default hairline border colour.
  static const Color darkBorder = Color(0xFF45485A);

  /// Dark: subtler border used for dividers.
  static const Color darkBorderSubtle = Color(0xFF303341);

  /// Dark: primary text colour.
  static const Color darkTextPrimary = Color(0xFFF4F4FB);

  /// Dark: muted/secondary text colour.
  static const Color darkTextMuted = Color(0xFFB0B2C5);

  /// Dark: brand accent colour — violet readable as link text on dark
  /// surfaces and as a filled button with dark lettering.
  static const Color darkAccent = Color(0xFFBEA6FF);

  /// Dark: stronger accent used for pressed/hover states.
  static const Color darkAccentStrong = Color(0xFFD4C3FF);

  /// Dark: success foreground colour.
  static const Color darkSuccess = Color(0xFF73DEC5);

  /// Dark: success surface colour for badges and banners.
  static const Color darkSuccessSurface = Color(0xFF193731);

  /// Dark: danger/error foreground colour.
  static const Color darkDanger = Color(0xFFFF94A0);

  /// Dark: danger/error surface colour.
  static const Color darkDangerSurface = Color(0xFF41232E);

  /// Dark: warning foreground colour.
  static const Color darkWarning = Color(0xFFF6C484);

  /// Dark: warning surface colour.
  static const Color darkWarningSurface = Color(0xFF392B1F);

  /// Dark: warning border colour.
  static const Color darkWarningBorder = Color(0xFFB28350);

  /// Dark: informational foreground colour.
  static const Color darkInfo = Color(0xFFC5AFFF);

  /// Dark: informational surface colour.
  static const Color darkInfoSurface = Color(0xFF342952);

  /// Dark: background of monospace code blocks.
  static const Color darkCodeBackground = Color(0xFF14151E);

  // --- Shared -------------------------------------------------------------

  /// Foreground on filled accent and danger surfaces in the light theme.
  static const Color onEmphasis = Color(0xFFFFFFFF);
}
