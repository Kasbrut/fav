import 'package:fav/core/router/app_router.dart';
import 'package:fav/core/theme/app_dimens.dart';
import 'package:fav/core/widgets/app_group.dart';
import 'package:fav/core/widgets/responsive_app_bar.dart';
import 'package:fav/core/widgets/responsive_content.dart';
import 'package:fav/core/widgets/section_header.dart';
import 'package:fav/features/settings/application/preferences_controller.dart';
import 'package:fav/features/settings/domain/app_language.dart';
import 'package:fav/features/settings/domain/app_theme_mode.dart';
import 'package:fav/features/settings/domain/locale_choice.dart';
import 'package:fav/features/settings/presentation/widgets/about_section.dart';
import 'package:fav/features/settings/presentation/widgets/app_lock_section.dart';
import 'package:fav/features/settings/presentation/widgets/danger_zone_section.dart';
import 'package:fav/features/settings/presentation/widgets/diagnostic_export_section.dart';
import 'package:fav/features/settings/presentation/widgets/section_radio_card.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Label for the current locale choice: the localized "follow system" string
/// or the selected language's endonym from [appLanguages].
String _localeLabel(AppLocalizations l10n, LocaleChoice choice) {
  final code = choice.code;
  if (code == null) return l10n.settingsLocaleSystem;
  for (final language in appLanguages) {
    if (language.code == code) return language.nativeName;
  }
  return l10n.settingsLocaleSystem;
}

/// Settings tab — appearance, language, security (app lock), about,
/// diagnostic and danger zone.
class SettingsScreen extends ConsumerWidget {
  /// Creates the screen.
  const SettingsScreen({super.key});

  Future<void> _openDetail(
    BuildContext context,
    String title,
    Widget child,
  ) async {
    final destination = await Navigator.of(context, rootNavigator: true)
        .push<String>(
          MaterialPageRoute(
            builder: (context) => Scaffold(
              appBar: ResponsiveAppBar(
                title: title,
                maxContentWidth: AppSizes.contentMaxWidth,
              ),
              body: child,
            ),
          ),
        );
    if (!context.mounted) return;
    if (destination == helpRoute) context.go(helpRoute);
    if (destination == settingsDiagnosticsRoute) {
      await context.push<void>(settingsDiagnosticsRoute);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context)!;
    final prefs = ref.watch(preferencesControllerProvider);
    final themes = [
      SectionRadioOption(
        value: AppThemeMode.system,
        label: t.settingsThemeSystem,
      ),
      SectionRadioOption(
        value: AppThemeMode.light,
        label: t.settingsThemeLight,
      ),
      SectionRadioOption(value: AppThemeMode.dark, label: t.settingsThemeDark),
    ];
    Future<void> pickTheme() async {
      final result = await showModalBottomSheet<AppThemeMode>(
        context: context,
        useSafeArea: true,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (context) => SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionHeader(label: t.settingsAppearanceSection),
              const SizedBox(height: AppSpacing.md),
              SectionRadioCard<AppThemeMode>(
                options: themes,
                value: prefs.themeMode,
                onChanged: (mode) => Navigator.pop(context, mode),
              ),
            ],
          ),
        ),
      );
      if (result != null && context.mounted) {
        await ref
            .read(preferencesControllerProvider.notifier)
            .setThemeMode(result);
      }
    }

    Widget link(
      IconData icon,
      String title,
      String subtitle,
      VoidCallback onTap,
    ) {
      return ListTile(
        leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      );
    }

    Widget heading(String label) => Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xl, bottom: AppSpacing.md),
      child: SectionHeader(label: label),
    );

    return Scaffold(
      appBar: ResponsiveAppBar(
        title: t.settingsTitle,
        landing: true,
        maxContentWidth: AppSizes.contentMaxWidth,
      ),
      body: ResponsiveContent(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.lg,
            AppSpacing.xxl,
          ),
          children: [
            AppGroup(
              children: [
                link(
                  Icons.light_mode_outlined,
                  t.settingsAppearanceSection,
                  themes
                      .singleWhere((option) => option.value == prefs.themeMode)
                      .label,
                  pickTheme,
                ),
                link(
                  Icons.language,
                  t.settingsLanguageSection,
                  _localeLabel(t, prefs.localeChoice),
                  () => context.push(settingsLanguageRoute),
                ),
              ],
            ),
            heading(t.settingsSecuritySection),
            AppGroup(
              children: [
                link(
                  Icons.fingerprint,
                  t.settingsAppLockTitle,
                  prefs.appLockEnabled
                      ? appLockTimeoutLabel(t, prefs.appLockTimeout)
                      : t.settingsAppLockOff,
                  () => _openDetail(
                    context,
                    t.settingsAppLockTitle,
                    const AppLockSection(),
                  ),
                ),
                link(
                  Icons.lock_outline,
                  t.backupTitle,
                  t.backupSettingsSubtitle,
                  () => context.push(settingsBackupRoute),
                ),
              ],
            ),
            heading(t.settingsDiagnosticSection),
            AppGroup(
              children: [
                link(
                  Icons.history,
                  t.journalTitle,
                  t.journalHint,
                  () => context.push(settingsDiagnosticsRoute),
                ),
                link(
                  Icons.monitor_heart_outlined,
                  t.settingsExtendedDiagnostic,
                  t.settingsDiagnosticReview,
                  () => _openDetail(
                    context,
                    t.settingsExtendedDiagnostic,
                    const DiagnosticExportSection(),
                  ),
                ),
              ],
            ),
            heading(t.settingsApplication),
            AppGroup(
              children: [
                link(
                  Icons.info_outline,
                  t.settingsAboutSection,
                  t.settingsFullName,
                  () => _openDetail(
                    context,
                    t.settingsAboutSection,
                    const AboutSection(),
                  ),
                ),
                link(
                  Icons.code,
                  t.scriptEditorTitle,
                  t.settingsScriptsBody,
                  () => context.push(settingsScriptsRoute),
                ),
              ],
            ),
            heading(t.settingsDangerZoneSection),
            const DangerZoneSection(),
          ],
        ),
      ),
    );
  }
}
