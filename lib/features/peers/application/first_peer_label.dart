import 'package:fav/l10n/app_localizations.dart';
import 'package:flutter/widgets.dart';

/// Resolve the label only when creating a peer. Existing names are user data.
String firstPeerLabel(Locale? appLocale) {
  final locale =
      appLocale ??
      basicLocaleListResolution(
        WidgetsBinding.instance.platformDispatcher.locales,
        AppLocalizations.supportedLocales,
      );
  return lookupAppLocalizations(locale).peerFirstClientLabel;
}
