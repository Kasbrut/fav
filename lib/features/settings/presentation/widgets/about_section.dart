import 'package:fav/core/router/app_router.dart';
import 'package:fav/core/theme/app_dimens.dart';
import 'package:fav/core/widgets/app_feature_header.dart';
import 'package:fav/core/widgets/app_group.dart';
import 'package:fav/core/widgets/responsive_content.dart';
import 'package:fav/core/widgets/section_header.dart';
import 'package:fav/features/help/presentation/external_link.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

const String _sourceCodeUrl = 'https://github.com/Kasbrut/fav';

/// Version, licenses, privacy information and links for this installation.
class AboutSection extends StatelessWidget {
  /// Creates the section.
  const AboutSection({super.key});

  Future<String> _version() async {
    try {
      final pkg = await PackageInfo.fromPlatform();
      return '${pkg.version}+${pkg.buildNumber}';
    } on Object {
      return '—';
    }
  }

  Future<void> _showPrivacy(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.settingsPrivacyDialogTitle),
        content: SingleChildScrollView(
          child: Text(l10n.settingsPrivacyDialogBody),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(l10n.settingsPrivacyDialogClose),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return SafeArea(
      child: ResponsiveContent(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            AppFeatureHeader(
              icon: Icons.shield_outlined,
              title: l10n.appTitle,
              subtitle: l10n.settingsFullName,
            ),
            const SizedBox(height: AppSpacing.xl),
            SectionHeader(label: l10n.settingsVersionLabel),
            const SizedBox(height: AppSpacing.md),
            AppGroup(
              children: [
                ListTile(
                  leading: const Icon(Icons.inventory_2_outlined),
                  title: FutureBuilder<String>(
                    future: _version(),
                    builder: (context, snap) => Text(snap.data ?? '…'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Text(l10n.settingsAboutBody),
            const SizedBox(height: AppSpacing.xl),
            SectionHeader(label: l10n.settingsAboutSection),
            const SizedBox(height: AppSpacing.md),
            AppGroup(
              children: [
                ListTile(
                  leading: const Icon(Icons.privacy_tip_outlined),
                  title: Text(l10n.settingsPrivacyTile),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _showPrivacy(context),
                ),
                ListTile(
                  leading: const Icon(Icons.menu_book_outlined),
                  title: Text(l10n.settingsLicensesTile),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => showLicensePage(
                    context: context,
                    applicationName: l10n.appTitle,
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.code),
                  title: Text(l10n.settingsSourceTile),
                  trailing: const Icon(Icons.open_in_new),
                  onTap: () => confirmAndLaunchExternal(
                    context,
                    Uri.parse(_sourceCodeUrl),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xl),
            AppGroup(
              children: [
                ListTile(
                  leading: const Icon(Icons.help_outline),
                  title: Text(l10n.navHelp),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.pop(context, helpRoute),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
