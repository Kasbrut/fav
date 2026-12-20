import 'package:fav/core/diagnostics/diagnostic_event.dart';
import 'package:fav/core/diagnostics/diagnostic_journal.dart';
import 'package:fav/core/errors/app_exception.dart';
import 'package:fav/core/errors/error_messages.dart';
import 'package:fav/core/theme/app_dimens.dart';
import 'package:fav/core/theme/app_semantic_colors.dart';
import 'package:fav/core/widgets/app_card.dart';
import 'package:fav/core/widgets/monospace_text.dart';
import 'package:fav/features/install/presentation/install_step_labels.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:intl/intl.dart';
import 'package:logger/logger.dart';
import 'package:material_ui/material_ui.dart';

/// One local observation, optionally accompanied by its exact export line.
class DiagnosticEntry extends StatelessWidget {
  /// Creates a journal row or an archive preview row.
  const DiagnosticEntry({required this.record, this.exportLine, super.key});

  /// Never derived from a raw server message.
  final DiagnosticRecord record;

  /// Supplied by the frozen snapshot for archive previews only.
  final String? exportLine;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final event = record.event;
    final (label, icon, color) = switch (event.kind.level) {
      Level.error => (
        t.journalError,
        Icons.error_outline,
        theme.colorScheme.error,
      ),
      Level.warning => (
        t.journalCaution,
        Icons.warning_amber,
        context.semantic.warning,
      ),
      _ => (t.journalInfo, Icons.info_outline, context.semantic.info),
    };
    final date = DateFormat.yMMMd(t.localeName);
    if (MediaQuery.alwaysUse24HourFormatOf(context)) {
      date.add_Hms();
    } else {
      date.add_jms();
    }
    final secondary = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AppCard(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.xs,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: AppSizes.statusIcon, color: color),
                    const SizedBox(width: AppSpacing.xs),
                    Flexible(
                      child: Text(label, style: theme.textTheme.labelLarge),
                    ),
                  ],
                ),
                Text(date.format(record.time.toLocal()), style: secondary),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(_description(t, event), style: theme.textTheme.titleSmall),
            const SizedBox(height: AppSpacing.xs),
            if (exportLine case final line?) ...[
              const Divider(),
              MonospaceText(line, selectable: false),
            ] else
              Wrap(
                spacing: AppSpacing.md,
                children: [
                  for (final code in [
                    event.kind.name,
                    ?event.code?.id,
                    ?event.step?.value,
                    ?event.phase?.name,
                  ])
                    MonospaceText(code, selectable: false, style: secondary),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

String _description(AppLocalizations t, DiagnosticEvent event) {
  final detail = switch (event.kind) {
    DiagnosticKind.errorReported => switch (event.code) {
      null => t.journalError,
      ErrorCode.runStepFailed => t.installFailedTitle,
      final code => localizedErrorMessage(t, code),
    },
    DiagnosticKind.remoteStepRunning => t.stepStatusRunning,
    DiagnosticKind.remoteStepDone => t.stepStatusDone,
    DiagnosticKind.remoteStepSkipped => t.stepStatusSkipped,
    DiagnosticKind.remoteStepError => t.stepStatusError,
    DiagnosticKind.remoteWarning => t.journalRemoteWarning,
    DiagnosticKind.installIdle =>
      '${t.helpInstallTitle} · ${t.stepStatusPending}',
    DiagnosticKind.installPreparing => t.installPreparing,
    DiagnosticKind.installTargetVerified => t.journalTarget,
    DiagnosticKind.installScriptsSelected => t.journalScripts,
    DiagnosticKind.installConfirmation => t.journalConfirmation,
    DiagnosticKind.installResuming => t.journalResuming,
    DiagnosticKind.installRunning => t.installProgressTitle,
    DiagnosticKind.installAntiLockout => t.journalAccess,
    DiagnosticKind.installHardening => t.journalHardening,
    DiagnosticKind.installSucceeded => t.installSuccessTitle,
    DiagnosticKind.installCancelled => t.journalCancelled,
    DiagnosticKind.installFailed => t.installFailedTitle,
    DiagnosticKind.installWarning => t.journalInstallWarning,
    DiagnosticKind.packageBaselineMissing => t.journalBaselineMissing,
    DiagnosticKind.packageResultMissing => t.journalResultMissing,
    DiagnosticKind.aptEmpty => t.aptSystemEmpty,
    DiagnosticKind.aptIncomplete => t.aptPlanIncomplete,
    DiagnosticKind.aptMatched => t.aptPlanMatched,
    DiagnosticKind.aptReady => t.journalAptReady,
    DiagnosticKind.aptBusy => t.aptPlanBusy,
    DiagnosticKind.aptHeld => t.aptPlanHeld,
    DiagnosticKind.aptChanged => t.aptPlanChanged,
    DiagnosticKind.aptUnavailable => t.aptPlanUnavailable,
    DiagnosticKind.aptHealth => t.aptHealth,
    DiagnosticKind.aptFailed => t.journalAptFailed,
    DiagnosticKind.aptUnknown => t.aptUncertain,
    DiagnosticKind.aptDone => t.aptDone,
    DiagnosticKind.aptReboot => t.aptReboot,
  };
  final phase = switch (event.phase) {
    AptPhase.check => t.journalAptCheck,
    AptPhase.systemPreview => '${t.aptPlanTitle} · ${t.aptWhole}',
    AptPhase.prepare => t.journalAptPrepare,
    AptPhase.apply => t.journalAptApply,
    AptPhase.status => 'APT · ${t.aptLast}',
    null => null,
  };
  return [
    ?phase,
    if (event.step case final step?) installStepLabel(t, step.value),
    detail,
  ].join(' · ');
}
