import 'package:fav/core/theme/app_dimens.dart';
import 'package:fav/core/widgets/app_banner.dart';
import 'package:fav/core/widgets/responsive_content.dart';
import 'package:fav/features/settings/application/diagnostic_export.dart';
import 'package:fav/features/settings/presentation/widgets/diagnostic_entry.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Displays the complete filtered payload lazily, even for large archives.
class DiagnosticPreview extends StatelessWidget {
  /// Creates a preview of the selected events.
  const DiagnosticPreview({required this.snapshot, super.key});

  /// Frozen records that will be written if the user confirms.
  final DiagnosticExport snapshot;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    return Dialog.fullscreen(
      child: SafeArea(
        child: ResponsiveContent(
          child: Column(
            children: [
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  itemCount: snapshot.count + 1,
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(
                            header: true,
                            child: Text(
                              '${t.journalPreview} (${snapshot.count})',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          AppBanner(
                            icon: Icons.lock_open_outlined,
                            variant: AppBannerVariant.warning,
                            message: t.journalWarning,
                          ),
                          const SizedBox(height: AppSpacing.lg),
                        ],
                      );
                    }
                    return DiagnosticEntry(
                      record: snapshot.recordAt(index - 1),
                      exportLine: snapshot.line(index - 1),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: OverflowBar(
                  spacing: AppSpacing.sm,
                  alignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(t.actionCancel),
                    ),
                    FilledButton.icon(
                      onPressed: () => Navigator.pop(context, true),
                      icon: const Icon(Icons.save_outlined),
                      label: Text(t.actionSave),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
