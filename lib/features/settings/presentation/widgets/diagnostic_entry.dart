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
  const DiagnosticEntry({
    required this.record,
    this.exportLine,
    this.endOfDay = true,
    super.key,
  });

  /// Never derived from a raw server message.
  final DiagnosticRecord record;

  /// Ends the connector before the next date heading.
  final bool endOfDay;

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
    final local = record.time.toLocal();
    final text = theme.textTheme;
    final secondary = text.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final clock = MediaQuery.alwaysUse24HourFormatOf(context)
        ? DateFormat.Hms(t.localeName)
        : DateFormat.jms(t.localeName);
    final description = _description(t, event);
    final stamp = clock.format(local);
    final completed = switch (event.kind) {
      DiagnosticKind.remoteStepDone ||
      DiagnosticKind.installSucceeded ||
      DiagnosticKind.aptDone => true,
      _ => false,
    };
    final tone = completed ? context.semantic.success : color;
    final symbol = Icon(
      completed ? Icons.check_rounded : icon,
      size: AppSizes.statusIcon,
      color: tone,
    );
    if (exportLine case final line?) {
      return Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        child: AppCard(
          padding: EdgeInsets.zero,
          child: ExpansionTile(
            leading: symbol,
            title: Text(description),
            subtitle: Wrap(
              spacing: AppSpacing.sm,
              children: [
                Text(label, style: secondary),
                Text(
                  '${DateFormat.yMMMd(t.localeName).format(local)} · $stamp',
                  style: secondary,
                ),
              ],
            ),
            childrenPadding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              0,
              AppSpacing.lg,
              AppSpacing.lg,
            ),
            children: [MonospaceText(line, selectable: false)],
          ),
        ),
      );
    }
    const marker = 32.0;
    final timestamp = Text(stamp, style: secondary);
    final title = Text(description, style: text.titleMedium);
    return Stack(
      children: [
        if (!endOfDay)
          PositionedDirectional(
            top: marker,
            bottom: 0,
            start: marker / 2,
            width: 1,
            child: ColoredBox(color: theme.colorScheme.outlineVariant),
          ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: marker,
              height: marker,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: tone.withValues(alpha: .12),
              ),
              child: symbol,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(
                  top: AppSpacing.xs,
                  bottom: AppSpacing.xl,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LayoutBuilder(
                      builder: (context, constraints) {
                        if (constraints.maxWidth <
                            MediaQuery.textScalerOf(context).scale(14) * 20) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [title, timestamp],
                          );
                        }
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: title),
                            const SizedBox(width: AppSpacing.sm),
                            ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: constraints.maxWidth * .4,
                              ),
                              child: timestamp,
                            ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      spacing: AppSpacing.sm,
                      children: [
                        Text(label, style: secondary),
                        for (final code in [
                          event.kind.name,
                          ?event.code?.id,
                          ?event.step?.value,
                          ?event.phase?.name,
                        ])
                          MonospaceText(
                            code,
                            selectable: false,
                            style: secondary,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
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
