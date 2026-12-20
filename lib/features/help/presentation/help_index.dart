import 'package:fav/core/errors/app_exception.dart';
import 'package:fav/core/errors/error_messages.dart';
import 'package:fav/features/help/domain/glossary_entries.dart';
import 'package:fav/features/help/presentation/widgets/help_search.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The catalogues used by both the hub and the detail routes.
List<HelpEntry> glossaryIndex(AppLocalizations t) => [
  for (final term in glossaryEntries)
    HelpEntry(
      '/help/glossary/${term.slug}',
      Icons.menu_book_outlined,
      _lookup(t, term.titleKey),
      description: _lookup(t, term.bodyKey),
    ),
];

/// Error codes, localized symptoms and resolutions.
List<HelpEntry> errorIndex(AppLocalizations t) => [
  for (final code in ErrorCode.values)
    HelpEntry(
      '/help/errors/${code.id}',
      Icons.error_outline,
      localizedErrorMessage(t, code),
      subtitle: code.id,
      description:
          '${localizedErrorCause(t, code)} ${localizedErrorFix(t, code)}',
    ),
];

/// Maps a known ARB key name to its localized string.
///
/// Since [AppLocalizations] is code-generated and has no reflection, we
/// hand-roll a switch covering the localized glossary keys. The
/// `glossary_arb_keys_test.dart` test catches any drift between this switch
/// and the [glossaryEntries] registry.
String _lookup(AppLocalizations l10n, String key) {
  switch (key) {
    case 'glossaryAllowedIpsTitle':
      return l10n.glossaryAllowedIpsTitle;
    case 'glossaryAllowedIpsBody':
      return l10n.glossaryAllowedIpsBody;
    case 'glossaryDnsTitle':
      return l10n.glossaryDnsTitle;
    case 'glossaryDnsBody':
      return l10n.glossaryDnsBody;
    case 'glossaryFingerprintTitle':
      return l10n.glossaryFingerprintTitle;
    case 'glossaryFingerprintBody':
      return l10n.glossaryFingerprintBody;
    case 'glossaryFirewallTitle':
      return l10n.glossaryFirewallTitle;
    case 'glossaryFirewallBody':
      return l10n.glossaryFirewallBody;
    case 'glossaryHardeningTitle':
      return l10n.glossaryHardeningTitle;
    case 'glossaryHardeningBody':
      return l10n.glossaryHardeningBody;
    case 'glossaryHandshakeTitle':
      return l10n.glossaryHandshakeTitle;
    case 'glossaryHandshakeBody':
      return l10n.glossaryHandshakeBody;
    case 'glossaryMtuTitle':
      return l10n.glossaryMtuTitle;
    case 'glossaryMtuBody':
      return l10n.glossaryMtuBody;
    case 'glossaryPeerTitle':
      return l10n.glossaryPeerTitle;
    case 'glossaryPeerBody':
      return l10n.glossaryPeerBody;
    case 'glossaryPublicPrivateKeyTitle':
      return l10n.glossaryPublicPrivateKeyTitle;
    case 'glossaryPublicPrivateKeyBody':
      return l10n.glossaryPublicPrivateKeyBody;
    case 'glossarySshTitle':
      return l10n.glossarySshTitle;
    case 'glossarySshBody':
      return l10n.glossarySshBody;
    case 'glossarySubnetTitle':
      return l10n.glossarySubnetTitle;
    case 'glossarySubnetBody':
      return l10n.glossarySubnetBody;
    case 'glossarySudoTitle':
      return l10n.glossarySudoTitle;
    case 'glossarySudoBody':
      return l10n.glossarySudoBody;
    case 'glossaryUdpPortTitle':
      return l10n.glossaryUdpPortTitle;
    case 'glossaryUdpPortBody':
      return l10n.glossaryUdpPortBody;
    case 'glossaryVpnTitle':
      return l10n.glossaryVpnTitle;
    case 'glossaryVpnBody':
      return l10n.glossaryVpnBody;
    case 'glossaryWireguardTitle':
      return l10n.glossaryWireguardTitle;
    case 'glossaryWireguardBody':
      return l10n.glossaryWireguardBody;
  }
  return key;
}
