import 'package:fav/core/errors/app_exception.dart';
import 'package:fav/core/theme/app_dimens.dart';
import 'package:fav/core/widgets/app_adaptive_dialog.dart';
import 'package:fav/core/widgets/app_banner.dart';
import 'package:fav/core/widgets/app_feature_header.dart';
import 'package:fav/core/widgets/app_group.dart';
import 'package:fav/features/help/presentation/error_help_link.dart';
import 'package:fav/features/install/domain/ssh_client.dart';
import 'package:fav/features/servers/application/apt_transaction.dart';
import 'package:fav/features/servers/application/package_check.dart';
import 'package:fav/features/servers/domain/server.dart';
import 'package:fav/features/servers/presentation/widgets/host_key_dialog.dart';
import 'package:fav/features/servers/presentation/widgets/package_update_card.dart';
import 'package:fav/features/servers/presentation/widgets/password_prompt_dialog.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Review and apply are deliberately separate gestures. Leaving the dialog
/// drops the reviewed plan and never aborts a server-side dpkg operation.
class AptMaintenanceDialog extends ConsumerStatefulWidget {
  /// Start with the restricted scope every time.
  const AptMaintenanceDialog({required this.server, super.key});

  /// The installation being managed.
  final Server server;

  @override
  ConsumerState<AptMaintenanceDialog> createState() =>
      _AptMaintenanceDialogState();
}

class _AptMaintenanceDialogState extends ConsumerState<AptMaintenanceDialog> {
  bool _system = false;
  bool _last = false;
  bool _prompting = false;
  AptTransaction? _tx;
  AptResult? _result;
  String? _password;

  @override
  void dispose() {
    _tx?.detach();
    _password = null;
    super.dispose();
  }

  Future<void> _start({required bool last}) async {
    if (_prompting || _tx != null) return;
    final server = widget.server;
    _prompting = true;
    if (server.requiresPasswordForSsh || server.username != 'root') {
      final t = AppLocalizations.of(context)!;
      final entered = await showPasswordPrompt(
        context,
        server.requiresPasswordForSsh
            ? '${server.username}@${server.host}'
            : t.teardownPasswordPromptTarget,
      );
      if (!mounted) return;
      if (entered == null || entered.isEmpty) {
        _prompting = false;
        return;
      }
      _password = entered;
    }
    _last = last;
    _tx = ref.read(aptTransactionProvider)(server, _system);
    await _run();
  }

  Future<void> _run({AptResult? approved}) async {
    if (_result?.state.running ?? false) return;
    final tx = _tx!;
    setState(
      () => _result = AptResult(
        approved == null ? AptState.preparing : AptState.applying,
      ),
    );
    final scope = packageScope(widget.server);
    if (scope != null) {
      ref.invalidate(packageCheckProvider(scope));
    }
    AptResult next;
    try {
      next = _last
          ? await tx.latest(_password)
          : approved == null
          ? await tx.prepare(_password)
          : await tx.apply(approved, _password);
    } on HostKeyUnknownException catch (pending) {
      if (!mounted) return;
      if (approved == null) {
        final trusted = await confirmPendingHostKey(context, ref, pending);
        if (!mounted) return;
        if (!trusted) {
          Navigator.pop(context);
          return;
        }
        tx.detach();
        _tx = ref.read(aptTransactionProvider)(widget.server, _system);
        _result = null;
        return await _run();
      }
      // Never replay an install, including after postflight reconnect.
      next = const AptResult(AptState.unknown);
    } on AppException catch (error) {
      if (!mounted) return;
      showErrorSnackBar(context, ref, error.code);
      next = const AptResult(AptState.unknown);
    } on Object {
      next = const AptResult(AptState.unknown);
    }
    if (!mounted) return;
    if (_last || next.state != AptState.ready) _password = null;
    setState(() => _result = next);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final result = _result;
    final scope = (result?.lastSystem ?? _system) ? t.aptWhole : t.aptFav;
    final review =
        !_last && result?.state == AptState.ready && result!.changes.isNotEmpty;
    final title = result == null
        ? t.aptManage
        : _last
        ? result.lastSystem == null
              ? t.aptLast
              : '${t.aptLast} · $scope'
        : scope;
    final message = switch (result?.state) {
      null => t.aptPrepareHint,
      AptState.preparing || AptState.applying => t.aptWorking,
      AptState.busy => t.aptPlanBusy,
      AptState.held => t.aptPlanHeld,
      AptState.changed => t.aptPlanChanged,
      AptState.failed => t.aptPlanUnavailable,
      AptState.health => t.aptHealth,
      AptState.empty => t.aptSystemEmpty,
      AptState.ready => review ? t.aptConfirmHint : t.aptPlanMatched,
      AptState.done => t.aptDone,
      AptState.reboot => t.aptReboot,
      AptState.unknown || AptState.idle => t.aptUncertain,
    };
    final header = AppFeatureHeader(
      icon: _last
          ? Icons.history
          : result == null
          ? Icons.tune
          : Icons.inventory_2_outlined,
      title: review ? '$title · ${result.changes.length}' : title,
      subtitle: widget.server.host,
    );
    final running = result?.state.running ?? false;
    return AppAdaptiveDialog(
      body: review
          ? PackagePlanList(
              changes: result.changes,
              header: header,
              hint: message,
              approval: true,
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  header,
                  const SizedBox(height: AppSpacing.lg),
                  if (result == null) ...[
                    RadioGroup<bool>(
                      groupValue: _system,
                      onChanged: (value) {
                        if (value != null) setState(() => _system = value);
                      },
                      child: AppGroup(
                        children: [
                          RadioListTile<bool>(
                            controlAffinity: ListTileControlAffinity.trailing,
                            title: Text(t.aptFav),
                            value: false,
                          ),
                          RadioListTile<bool>(
                            controlAffinity: ListTileControlAffinity.trailing,
                            title: Text(t.aptWhole),
                            subtitle: Text(t.aptPlanShared),
                            value: true,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    AppBanner(
                      message: message,
                      icon: _system ? Icons.warning_amber : Icons.lock_outline,
                      variant: _system
                          ? AppBannerVariant.warning
                          : AppBannerVariant.info,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    AppGroup(
                      children: [
                        ListTile(
                          leading: const Icon(Icons.history),
                          title: Text(t.aptLast),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => _start(last: true),
                        ),
                      ],
                    ),
                  ] else ...[
                    if (running) ...[
                      const LinearProgressIndicator(),
                      const SizedBox(height: AppSpacing.md),
                    ],
                    Semantics(
                      liveRegion: true,
                      child: AppBanner(
                        message: message,
                        variant: switch (result.state) {
                          AptState.done => AppBannerVariant.success,
                          AptState.health ||
                          AptState.failed => AppBannerVariant.danger,
                          AptState.preparing ||
                          AptState.applying ||
                          AptState.empty ||
                          AptState.ready => AppBannerVariant.info,
                          _ => AppBannerVariant.warning,
                        },
                        icon: result.state == AptState.done
                            ? Icons.check_circle_outline
                            : Icons.info_outline,
                      ),
                    ),
                  ],
                ],
              ),
            ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(
            result == null || review
                ? t.actionCancel
                : MaterialLocalizations.of(context).closeButtonLabel,
          ),
        ),
        if (result == null)
          FilledButton.icon(
            onPressed: () => _start(last: false),
            icon: const Icon(Icons.lock_outline),
            label: Text(t.aptPrepare),
          ),
        if (review)
          FilledButton.icon(
            onPressed: () => _run(approved: result),
            icon: const Icon(Icons.download_outlined),
            label: Text(t.aptApply),
          ),
      ],
    );
  }
}
