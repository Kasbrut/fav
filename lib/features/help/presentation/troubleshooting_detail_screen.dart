import 'package:fav/core/errors/app_exception.dart';
import 'package:fav/core/errors/error_messages.dart';
import 'package:fav/core/theme/app_dimens.dart';
import 'package:fav/core/widgets/app_group.dart';
import 'package:fav/core/widgets/responsive_app_bar.dart';
import 'package:fav/core/widgets/responsive_content.dart';
import 'package:fav/features/settings/presentation/diagnostic_screen.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Detail card for a single [ErrorCode] — shows the message, cause, fix.
class TroubleshootingDetailScreen extends StatelessWidget {
  /// Creates the screen.
  const TroubleshootingDetailScreen({required this.code, super.key});

  /// `ErrorCode.id` value from the URL parameter (e.g. `ERR-CONN-01`).
  final String code;

  ErrorCode? _resolve() {
    for (final c in ErrorCode.values) {
      if (c.id == code) return c;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final resolved = _resolve();
    if (resolved == null) {
      return Scaffold(
        appBar: ResponsiveAppBar(
          title: code,
          maxContentWidth: AppSizes.contentMaxWidth,
        ),
        body: Center(child: Text(l10n.helpTroubleshootingTitle)),
      );
    }
    final theme = Theme.of(context);
    return Scaffold(
      appBar: ResponsiveAppBar(
        title: resolved.id,
        maxContentWidth: AppSizes.contentMaxWidth,
      ),
      body: ResponsiveContent(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.xxl,
          ),
          children: [
            Text(
              l10n.helpTroubleshootingWhatHappened,
              style: theme.textTheme.titleSmall?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              localizedErrorMessage(l10n, resolved),
              style: theme.textTheme.headlineSmall,
            ),
            for (final (title, description) in [
              (
                l10n.helpTroubleshootingWhyHappens,
                localizedErrorCause(l10n, resolved),
              ),
              (
                l10n.helpTroubleshootingHowToFix,
                localizedErrorFix(l10n, resolved),
              ),
            ]) ...[
              const SizedBox(height: AppSpacing.xl),
              Text(title, style: theme.textTheme.titleLarge),
              const SizedBox(height: AppSpacing.sm),
              Text(description, style: theme.textTheme.bodyLarge),
            ],
            const SizedBox(height: AppSpacing.xl),
            AppGroup(
              children: [
                if (resolved == ErrorCode.authNoSudo)
                  ListTile(
                    leading: const Icon(Icons.menu_book_outlined),
                    title: Text(l10n.glossarySudoTitle),
                    subtitle: Text(l10n.helpGlossaryTitle),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/help/glossary/sudo'),
                  ),
                ListTile(
                  leading: const Icon(Icons.history),
                  title: Text(l10n.journalTitle),
                  trailing: const Icon(Icons.chevron_right),
                  // Preserve the caller's stack. Switching shell branches
                  // here would discard the error and the operation behind it.
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const DiagnosticScreen(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            OutlinedButton.icon(
              onPressed: () =>
                  context.push('/help/report-issue?code=${resolved.id}'),
              icon: const Icon(Icons.bug_report_outlined),
              label: Text(l10n.helpHubReportIssue),
            ),
          ],
        ),
      ),
    );
  }
}
