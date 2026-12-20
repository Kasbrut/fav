import 'package:fav/core/router/app_router.dart';
import 'package:fav/core/theme/app_dimens.dart';
import 'package:fav/core/widgets/app_feature_header.dart';
import 'package:fav/core/widgets/app_group.dart';
import 'package:fav/core/widgets/app_page_body.dart';
import 'package:fav/core/widgets/code_block.dart';
import 'package:fav/core/widgets/primary_button.dart';
import 'package:fav/core/widgets/section_header.dart';
import 'package:fav/features/settings/application/extended_diagnostic_provider.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:material_ui/material_ui.dart';

final FutureProviderFamily<String, Locale> _bundle = FutureProvider.autoDispose
    .family<String, Locale>(
      (ref, locale) => ref.watch(extendedDiagnosticProvider)(uiLocale: locale),
    );

/// Previews the exact sanitized data that will be copied on confirmation.
class DiagnosticExportSection extends ConsumerWidget {
  /// Creates the section.
  const DiagnosticExportSection({super.key});

  Future<void> _onCopy(BuildContext context, String bundle) async {
    final t = AppLocalizations.of(context)!;
    try {
      await Clipboard.setData(ClipboardData(text: bundle));
    } on Object {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${t.actionCopy} · ${t.stepStatusError}'),
            action: SnackBarAction(
              label: t.actionRetry,
              onPressed: () async {
                if (context.mounted) await _onCopy(context, bundle);
              },
            ),
          ),
        );
      }
      return;
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        AppPageBody.feedback(context, t.settingsDiagnosticCopiedSnackbar),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context)!;
    final provider = _bundle(Localizations.localeOf(context));
    final snapshot = ref.watch(provider);
    final data = snapshot.asData?.value;
    Widget details(IconData icon, String title, String body) => ExpansionTile(
      leading: Icon(icon),
      title: Text(title),
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      childrenPadding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
      children: [Text(body)],
    );
    return AppPageBody(
      action: PrimaryButton(
        label: t.settingsDiagnosticCopyButton,
        icon: Icons.copy,
        onPressed: data == null ? null : () => _onCopy(context, data),
      ),
      children: [
        AppFeatureHeader(
          icon: Icons.monitor_heart_outlined,
          title: t.settingsExtendedDiagnostic,
          subtitle: t.settingsDiagnosticReview,
        ),
        const SizedBox(height: AppSpacing.xl),
        SectionHeader(label: t.settingsDiagnosticContentsHeader),
        const SizedBox(height: AppSpacing.md),
        AppGroup(
          children: [
            details(
              Icons.check,
              t.settingsDiagnosticIncludedHeader,
              t.settingsDiagnosticIncludedList,
            ),
            details(
              Icons.lock_outline,
              t.settingsDiagnosticExcludedHeader,
              t.settingsDiagnosticExcludedList,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xl),
        if (data != null)
          CodeBlock(content: data, selectable: false)
        else if (snapshot.hasError) ...[
          Text(t.helpContentLoadError),
          TextButton(
            onPressed: () => ref.invalidate(provider),
            child: Text(t.actionRetry),
          ),
        ] else
          const LinearProgressIndicator(),
        const SizedBox(height: AppSpacing.lg),
        AppGroup(
          children: [
            ListTile(
              leading: const Icon(Icons.history),
              title: Text(t.journalTitle),
              subtitle: Text(t.journalHint),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.pop(context, settingsDiagnosticsRoute),
            ),
          ],
        ),
      ],
    );
  }
}
