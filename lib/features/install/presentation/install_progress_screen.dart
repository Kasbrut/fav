import 'dart:async';

import 'package:fav/core/errors/error_messages.dart';
import 'package:fav/core/router/app_router.dart';
import 'package:fav/core/theme/app_dimens.dart';
import 'package:fav/core/theme/app_semantic_colors.dart';
import 'package:fav/core/utils/log_scrubber.dart';
import 'package:fav/core/widgets/app_banner.dart';
import 'package:fav/core/widgets/app_card.dart';
import 'package:fav/core/widgets/app_feature_header.dart';
import 'package:fav/core/widgets/app_group.dart';
import 'package:fav/core/widgets/app_page_body.dart';
import 'package:fav/core/widgets/code_block.dart';
import 'package:fav/core/widgets/detail_row.dart';
import 'package:fav/core/widgets/expandable_details.dart';
import 'package:fav/core/widgets/install_step_tile.dart';
import 'package:fav/core/widgets/monospace_text.dart';
import 'package:fav/core/widgets/primary_button.dart';
import 'package:fav/core/widgets/secondary_button.dart';
import 'package:fav/core/widgets/section_header.dart';
import 'package:fav/features/help/application/recent_errors_provider.dart';
import 'package:fav/features/help/presentation/error_help_link.dart';
import 'package:fav/features/install/application/install_controller.dart';
import 'package:fav/features/install/application/run_polling_controller.dart';
import 'package:fav/features/install/domain/install_run.dart';
import 'package:fav/features/install/domain/install_step.dart';
import 'package:fav/features/install/domain/package_snapshot.dart';
import 'package:fav/features/install/presentation/install_step_labels.dart';
import 'package:fav/features/servers/application/server_list_controller.dart';
import 'package:fav/features/servers/domain/server.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

/// Shows the progress of a detached installation run (spec §9.1).
class InstallProgressScreen extends ConsumerWidget {
  /// Creates the install progress screen.
  const InstallProgressScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(installControllerProvider);
    ref.listen(installControllerProvider, (previous, next) {
      if (next is InstallNeedsConfirmation) {
        unawaited(_showReinstallDialog(context, ref, next.server, l10n));
      } else if (next is InstallFailure) {
        // Record the failure exactly once, on the transition into the failed
        // state, rather than on every rebuild of the failure view. Every path
        // to this screen (fresh install, recovered run) reaches failure while
        // the screen is mounted, so the transition is always observed here.
        unawaited(
          ref.read(recentErrorsProvider.notifier).record(next.error.code),
        );
      }
    });
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(l10n.installProgressTitle),
        actions: [
          if (state is InstallRunning ||
              state is InstallHardening ||
              state is InstallAntiLockout)
            IconButton(
              tooltip: l10n.runViewLog,
              icon: const Icon(Icons.terminal),
              onPressed: () => _showRunLog(context, ref),
            ),
        ],
      ),
      body: SafeArea(
        child: switch (state) {
          InstallIdle() ||
          InstallPreparing() ||
          InstallNeedsConfirmation() => _PreparingView(l10n: l10n),
          InstallRunning(:final run) => _RunningView(run: run, l10n: l10n),
          InstallAntiLockout(:final run) => _RunningView(
            run: run,
            l10n: l10n,
            antiLockout: true,
          ),
          InstallHardening(:final run) => _RunningView(
            run: run,
            l10n: l10n,
            hardening: true,
          ),
          InstallSuccess() => _SuccessView(state: state, l10n: l10n),
          InstallFailure() => _FailureView(state: state, l10n: l10n),
        },
      ),
    );
  }

  Future<void> _showReinstallDialog(
    BuildContext context,
    WidgetRef ref,
    Server server,
    AppLocalizations l10n,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Text(l10n.secondInstallTitle),
        content: Text(l10n.secondInstallMessage(server.label)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.actionCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.actionReinstall),
          ),
        ],
      ),
    );
    final controller = ref.read(installControllerProvider.notifier);
    if (confirmed ?? false) {
      await controller.confirmReinstall();
    } else {
      controller.cancel();
      if (context.mounted) {
        context.go(serverListRoute);
      }
    }
  }
}

/// Builds the run reference (`server name · run id`) for a run.
String _runSubtitle(WidgetRef ref, AppLocalizations l10n, InstallRun run) {
  final servers =
      ref.watch(serverListControllerProvider).value ?? const <Server>[];
  final matches = servers.where((server) => server.id == run.serverId);
  final shortId = run.runId.length >= 6 ? run.runId.substring(0, 6) : run.runId;
  final runRef = l10n.installRunReference(shortId);
  return matches.isEmpty ? runRef : '${matches.first.label} · $runRef';
}

/// Opens the full installation log in a bottom sheet with copy and share
/// actions, so a non-technical user can hand the log to someone who can help.
Future<void> _showRunLog(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context)!;
  final messenger = ScaffoldMessenger.of(context);
  final log = await ref.read(installControllerProvider.notifier).fetchRunLog();
  if (!context.mounted) {
    return;
  }
  final hasLog = log.isNotEmpty;
  final content = hasLog ? log : '—';
  // What leaves the device (clipboard, share sheet) holds the same bar as
  // the bug-report scrubber — usernames, IPs, hostnames, fingerprints
  // masked. The sheet itself stays verbatim: it is an on-device diagnostic
  // (audit L6).
  final exported = hasLog ? scrubLog(log.split('\n')) : content;
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) {
      final theme = Theme.of(context);
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            AppSpacing.lg,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.runLogTitle,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.actionCopy,
                    icon: const Icon(Icons.copy_outlined),
                    onPressed: hasLog
                        ? () async {
                            await Clipboard.setData(
                              ClipboardData(text: exported),
                            );
                            messenger.showSnackBar(
                              SnackBar(content: Text(l10n.logCopied)),
                            );
                          }
                        : null,
                  ),
                  IconButton(
                    tooltip: l10n.actionShare,
                    icon: const Icon(Icons.ios_share),
                    onPressed: hasLog
                        ? () => unawaited(
                            SharePlus.instance.share(
                              ShareParams(
                                text: exported,
                                subject: l10n.runLogTitle,
                                sharePositionOrigin:
                                    (context.findRenderObject()! as RenderBox)
                                        .localToGlobal(Offset.zero) &
                                    (context.findRenderObject()! as RenderBox)
                                        .size,
                              ),
                            ),
                          )
                        : null,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Flexible(
                child: SingleChildScrollView(
                  child: CodeBlock(content: content),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Formats a run duration as `M:SS`.
String _formatElapsed(Duration elapsed) {
  final minutes = elapsed.inMinutes;
  final seconds = elapsed.inSeconds % 60;
  return '$minutes:${seconds.toString().padLeft(2, '0')}';
}

/// Formats a step duration compactly (seconds, or whole minutes past 60 s).
String _formatStepDuration(AppLocalizations l10n, Duration duration) {
  final seconds = duration.inSeconds;
  return seconds < 60
      ? l10n.stepDurationSeconds(seconds)
      : l10n.stepDurationMinutes(duration.inMinutes);
}

class _PreparingView extends StatelessWidget {
  const _PreparingView({required this.l10n});

  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: AppSpacing.lg),
          Text(l10n.installPreparing),
        ],
      ),
    );
  }
}

class _RunningView extends ConsumerStatefulWidget {
  const _RunningView({
    required this.run,
    required this.l10n,
    this.antiLockout = false,
    this.hardening = false,
  });

  final InstallRun run;
  final AppLocalizations l10n;
  final bool antiLockout;
  final bool hardening;

  @override
  ConsumerState<_RunningView> createState() => _RunningViewState();
}

class _RunningViewState extends ConsumerState<_RunningView> {
  bool _isCancelling = false;

  @override
  Widget build(BuildContext context) {
    final run = widget.run;
    final l10n = widget.l10n;
    final polling = ref.watch(runPollingControllerProvider);
    final liveRun = polling.run ?? run;
    final steps = liveRun.steps;
    return AppPageBody(
      action: SecondaryButton(
        label: l10n.actionCancel,
        icon: Icons.cancel,
        isLoading: _isCancelling,
        onPressed: () {
          if (_isCancelling) return;
          setState(() => _isCancelling = true);
          ref.read(installControllerProvider.notifier).cancel();
        },
      ),
      children: [
        if (polling.connectionLost) ...[
          AppBanner(
            variant: AppBannerVariant.warning,
            icon: Icons.wifi_off,
            message: l10n.runConnectionLost,
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        if (liveRun.scriptWasModified) ...[
          AppBanner(
            variant: AppBannerVariant.warning,
            icon: Icons.warning_amber,
            message: l10n.scriptModifiedBanner,
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        _ProgressHeader(
          run: liveRun,
          l10n: l10n,
          reference: _runSubtitle(ref, l10n, liveRun),
          stage: widget.antiLockout
              ? l10n.antiLockoutInProgress
              : widget.hardening
              ? l10n.hardeningInProgress
              : null,
        ),
        const SizedBox(height: AppSpacing.lg),
        if (steps.isNotEmpty)
          AppGroup(
            children: [
              for (var i = 0; i < steps.length; i++)
                _StepTile(
                  step: steps[i],
                  l10n: l10n,
                  isFirst: i == 0,
                  isLast: i == steps.length - 1,
                  position: i + 1,
                ),
            ],
          ),
        const SizedBox(height: AppSpacing.lg),
        _RunDetails(
          hash: liveRun.scriptContentHash,
          l10n: l10n,
          onViewLog: () => _showRunLog(context, ref),
        ),
        const SizedBox(height: AppSpacing.lg),
      ],
    );
  }
}

/// The step count, elapsed time and progress bar shown above the step list.
class _ProgressHeader extends StatelessWidget {
  const _ProgressHeader({
    required this.run,
    required this.l10n,
    required this.reference,
    required this.stage,
  });

  final String reference;
  final String? stage;

  final InstallRun run;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final steps = run.steps;
    final total = steps.length;
    final completed = steps
        .where(
          (step) =>
              step.status == StepStatus.done ||
              step.status == StepStatus.skipped,
        )
        .length;
    final running = steps
        .where((step) => step.status == StepStatus.running)
        .firstOrNull;
    final current = total == 0
        ? 0
        : (completed + (running != null ? 1 : 0)).clamp(1, total);
    final elapsed = DateTime.now().difference(run.startedAt);
    final step = running == null ? null : installStepLabel(l10n, running.key);
    final progress = l10n.installProgressHeader(
      current,
      total,
      _formatElapsed(elapsed),
    );
    return Column(
      children: [
        AppFeatureHeader(
          icon: stage == null
              ? Icons.monitor_heart_outlined
              : Icons.lock_outline,
          title: stage ?? step ?? reference,
          subtitle: step == null && stage == null
              ? progress
              : '$reference · $progress',
        ),
        const SizedBox(height: AppSpacing.lg),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadii.badge),
          child: LinearProgressIndicator(
            value: total == 0 ? null : completed / total,
            minHeight: 6,
          ),
        ),
      ],
    );
  }
}

class _StepTile extends StatelessWidget {
  const _StepTile({
    required this.step,
    required this.l10n,
    required this.isFirst,
    required this.isLast,
    required this.position,
  });

  final InstallStep step;
  final AppLocalizations l10n;
  final bool isFirst;
  final bool isLast;
  final int position;

  @override
  Widget build(BuildContext context) {
    final status = switch (step.status) {
      StepStatus.pending => InstallStepStatusView.pending,
      StepStatus.running => InstallStepStatusView.running,
      StepStatus.done => InstallStepStatusView.done,
      StepStatus.error => InstallStepStatusView.error,
      StepStatus.skipped => InstallStepStatusView.skipped,
    };
    final startedAt = step.startedAt;
    final completedAt = step.completedAt;
    String? trailing;
    if (step.status == StepStatus.running) {
      trailing = l10n.stepInProgress;
    } else if (step.status == StepStatus.skipped) {
      trailing = l10n.stepStatusSkipped;
    } else if (step.status == StepStatus.done &&
        startedAt != null &&
        completedAt != null) {
      trailing = _formatStepDuration(l10n, completedAt.difference(startedAt));
    }
    final name = installStepLabel(l10n, step.key);
    final statusText = switch (step.status) {
      StepStatus.pending => l10n.stepStatusPending,
      StepStatus.running => l10n.stepStatusRunning,
      StepStatus.done => l10n.stepStatusDone,
      StepStatus.error => l10n.stepStatusError,
      StepStatus.skipped => l10n.stepStatusSkipped,
    };
    // One screen-reader phrase per step: name + status, plus the failure
    // detail when present, so the timeline's state is perceivable without
    // relying on the icon shape alone.
    final detail = step.errorMessage;
    final semanticLabel = detail == null
        ? l10n.installStepSemantic(name, statusText)
        : '${l10n.installStepSemantic(name, statusText)}. $detail';
    return InstallStepTile(
      name: name,
      status: status,
      detail: detail,
      trailing: trailing,
      position: position,
      isFirst: isFirst,
      isLast: isLast,
      semanticLabel: semanticLabel,
    );
  }
}

/// Diagnostic run metadata (script hash + full log), tucked behind a
/// disclosure so the running screen stays calm. The script-modified warning
/// stays outside this section: it is a security signal, not a detail.
class _RunDetails extends StatelessWidget {
  const _RunDetails({
    required this.hash,
    required this.l10n,
    required this.onViewLog,
  });

  final String? hash;
  final AppLocalizations l10n;
  final VoidCallback onViewLog;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: ExpandableDetails(
        title: l10n.runDetailsTitle,
        children: [
          Text(
            l10n.scriptHashLabel,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          MonospaceText(hash ?? '—'),
          const SizedBox(height: AppSpacing.md),
          SecondaryButton(
            label: l10n.runViewLog,
            icon: Icons.article,
            onPressed: onViewLog,
          ),
        ],
      ),
    );
  }
}

class _SuccessView extends ConsumerWidget {
  const _SuccessView({required this.state, required this.l10n});

  final InstallSuccess state;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final backup = state.configBackupPath;
    final hardeningIncomplete =
        state.lockoutWarning != null || state.hardeningWarning != null;
    final options = state.run.options;
    return AppPageBody(
      action: PrimaryButton(
        label: l10n.profileViewProfileAction,
        icon: Icons.qr_code_2,
        onPressed: () {
          ref.read(installControllerProvider.notifier).reset();
          context.go(profileResultPath(state.run.serverId));
        },
      ),

      secondaryAction: SecondaryButton(
        label: l10n.actionDone,
        onPressed: () {
          ref.read(installControllerProvider.notifier).reset();
          context.go(serverListRoute);
        },
      ),

      children: [
        AppFeatureHeader(
          icon: hardeningIncomplete ? Icons.warning_amber : Icons.check,
          title: hardeningIncomplete
              ? l10n.hardeningIncompleteTitle
              : l10n.installSuccessTitle,
          subtitle: _runSubtitle(ref, l10n, state.run),
        ),
        if (hardeningIncomplete) ...[
          const SizedBox(height: AppSpacing.lg),
          AppBanner(
            variant: AppBannerVariant.warning,
            icon: Icons.shield_outlined,
            message: [
              if (state.lockoutWarning != null) l10n.antiLockoutWarning,
              if (state.hardeningWarning != null) l10n.hardeningWarning,
            ].join('\n\n'),
          ),
        ] else ...[
          const SizedBox(height: AppSpacing.md),
          AppBanner(
            variant: AppBannerVariant.success,
            icon: Icons.check_circle_outline,
            message: l10n.installSuccessBody,
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        SectionHeader(label: l10n.advancedSectionWireguard),
        const SizedBox(height: AppSpacing.sm),
        AppCard(
          child: Column(
            children: [
              if (options != null) ...[
                DetailRow(
                  label: l10n.fieldInterfaceName,
                  value: options.interfaceName,
                ),
                DetailRow(label: l10n.fieldWgPort, value: '${options.wgPort}'),
                DetailRow(label: l10n.fieldVpnSubnet, value: options.vpnSubnet),
                const SizedBox(height: AppSpacing.md),
              ],
              _OutcomeRow(
                label: backup == null
                    ? l10n.configBackupNone
                    : l10n.configBackupDone(backup),
                neutral: backup == null,
              ),
              if (state.rootSshDisabled) ...[
                const SizedBox(height: AppSpacing.sm),
                _OutcomeRow(label: l10n.antiLockoutDisabled),
              ],
              if (state.hardeningApplied) ...[
                const SizedBox(height: AppSpacing.sm),
                _OutcomeRow(label: l10n.hardeningApplied),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        _PackageDetails(run: state.run),
      ],
    );
  }
}

/// A single "what changed" outcome row: a leading status icon and a label.
/// [neutral] downgrades it from a success check to an informational note
/// (e.g. "no previous configuration was found").
class _OutcomeRow extends StatelessWidget {
  const _OutcomeRow({required this.label, this.neutral = false});

  final String label;
  final bool neutral;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = neutral
        ? theme.colorScheme.onSurfaceVariant
        : context.semantic.success;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          neutral ? Icons.info_outline : Icons.check_circle,
          size: AppSizes.statusIcon,
          color: color,
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
      ],
    );
  }
}

class _FailureView extends ConsumerWidget {
  const _FailureView({required this.state, required this.l10n});

  final InstallFailure state;
  final AppLocalizations l10n;

  Future<void> _cleanup(BuildContext context, WidgetRef ref) async {
    final removed = await ref
        .read(installControllerProvider.notifier)
        .cleanupRun();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(removed ? l10n.cleanupDone : l10n.cleanupFailed),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The failure is recorded once on the state transition (see the
    // installControllerProvider listener), not here in build.
    final message = localizedErrorMessage(
      l10n,
      state.error.code,
      stepName: state.failedStepKey,
    );
    return AppPageBody(
      action: PrimaryButton(
        label: l10n.actionRestartInstall,
        onPressed: () {
          final controller = ref.read(installControllerProvider.notifier);
          final retryServer = controller.retryServer;
          controller.reset();
          context.go(addServerRoute, extra: retryServer);
        },
      ),

      secondaryAction: SecondaryButton(
        label: l10n.actionBackToServers,
        onPressed: () {
          ref.read(installControllerProvider.notifier).reset();
          context.go(serverListRoute);
        },
      ),

      children: [
        AppFeatureHeader(
          icon: Icons.error_outline,
          title: l10n.installFailedTitle,
          subtitle: state.run == null
              ? state.error.code.id
              : _runSubtitle(ref, l10n, state.run!),
        ),
        const SizedBox(height: AppSpacing.md),
        AppBanner(
          variant: AppBannerVariant.danger,
          icon: Icons.warning_amber_outlined,
          message: message,
        ),
        ErrorHelpButton(code: state.error.code),
        const SizedBox(height: AppSpacing.lg),
        // Diagnostics and advanced recovery, grouped out of the main path.
        // No run launched → no remote log to fetch (audit F11); the cleanup
        // stays: server files may exist when the launch failed after staging.
        _TechnicalDetails(
          detail: state.error.detail,
          l10n: l10n,
          onViewLog: state.run == null ? null : () => _showRunLog(context, ref),
          onCleanup: () => _cleanup(context, ref),
        ),
        if (state.run case final run?) ...[
          const SizedBox(height: AppSpacing.sm),
          _PackageDetails(run: run),
        ],
      ],
    );
  }
}

/// Collapsible diagnostics for the failure screen: the technical error
/// detail, the full log, and the cleanup tool — kept off the primary
/// recovery path but one tap away for whoever needs them.
class _TechnicalDetails extends StatelessWidget {
  const _TechnicalDetails({
    required this.detail,
    required this.l10n,
    required this.onViewLog,
    required this.onCleanup,
  });

  final String? detail;
  final AppLocalizations l10n;

  /// Opens the full run log; null when no run was ever launched, which
  /// hides the button entirely (audit F11).
  final VoidCallback? onViewLog;
  final VoidCallback onCleanup;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: ExpandableDetails(
        title: l10n.errorTechnicalDetails,
        children: [
          if (detail != null) ...[
            CodeBlock(content: detail!),
            const SizedBox(height: AppSpacing.md),
          ],
          if (onViewLog != null) ...[
            SecondaryButton(
              label: l10n.runViewLog,
              icon: Icons.article,
              onPressed: onViewLog,
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          SecondaryButton(
            label: l10n.actionCleanup,
            icon: Icons.cleaning_services,
            onPressed: onCleanup,
          ),
        ],
      ),
    );
  }
}

/// The same observation window applies to successful and failed installs.
class _PackageDetails extends StatelessWidget {
  const _PackageDetails({required this.run});

  final InstallRun run;

  @override
  Widget build(BuildContext context) {
    final before = run.packagesBefore;
    final after = run.packagesAfter;
    if (before == null && after == null && run.target == null) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context)!;
    final packages = <String>{
      ...?before?.versions.keys,
      ...?after?.versions.keys,
    };
    String display(PackageSnapshot? snapshot, String name) {
      if (snapshot == null || !snapshot.versions.containsKey(name)) {
        return l10n.packageUnknown;
      }
      return snapshot.versions[name] ?? l10n.packageAbsent;
    }

    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: ExpandableDetails(
        title: l10n.packageVersions,
        children: [
          if (packages.isEmpty)
            Text(l10n.packageUnknown)
          else ...[
            Text(
              l10n.packageObservationTimes,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.sm),
            for (final name in packages)
              DetailRow(
                label: name,
                value: '${display(before, name)} → ${display(after, name)}',
              ),
          ],
        ],
      ),
    );
  }
}
