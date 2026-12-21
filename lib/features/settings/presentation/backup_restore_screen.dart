import 'dart:async';

import 'package:fav/core/router/app_router.dart';
import 'package:fav/core/theme/app_dimens.dart';
import 'package:fav/core/widgets/app_banner.dart';
import 'package:fav/core/widgets/app_feature_header.dart';
import 'package:fav/core/widgets/app_group.dart';
import 'package:fav/core/widgets/app_page_body.dart';
import 'package:fav/core/widgets/app_text_field.dart';
import 'package:fav/core/widgets/primary_button.dart';
import 'package:fav/core/widgets/responsive_app_bar.dart';
import 'package:fav/core/widgets/section_header.dart';
import 'package:fav/features/servers/application/server_list_controller.dart';
import 'package:fav/features/servers/data/hive_server_repository.dart';
import 'package:fav/features/servers/domain/server.dart';
import 'package:fav/features/servers/presentation/widgets/password_prompt_dialog.dart';
import 'package:fav/features/settings/application/backup_service.dart';
import 'package:fav/features/settings/application/preferences_controller.dart';
import 'package:fav/features/settings/application/restore_server_service.dart';
import 'package:fav/features/settings/presentation/widgets/backup_dialog.dart';
import 'package:fav/features/settings/presentation/widgets/restore_review_dialog.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

typedef _ServerOutcome = ({String label, bool verified});

/// Creates encrypted backups and restores them into an empty installation.
class BackupRestoreScreen extends ConsumerStatefulWidget {
  /// Creates the screen.
  const BackupRestoreScreen({super.key});

  @override
  ConsumerState<BackupRestoreScreen> createState() =>
      _BackupRestoreScreenState();
}

class _BackupRestoreScreenState extends ConsumerState<BackupRestoreScreen> {
  bool _busy = false;
  bool _pendingLoaded = false;
  bool _localRecoveryFailed = false;
  String? _status;
  PendingRestore? _pendingRestore;
  List<Server> _pendingServers = const [];

  @override
  void initState() {
    super.initState();
    unawaited(Future<void>.microtask(_refreshPendingState));
  }

  Future<void> _refreshPendingState() async {
    if (!mounted) return;
    try {
      final service = ref.read(backupServiceProvider);
      await service.recoverInterruptedRestore();
      if (!mounted) return;
      final pending = service.pendingRestore;
      var servers = const <Server>[];
      final interrupted = service.interruptedRestore != null;
      if (pending != null) {
        final allServers = await ref.read(serverRepositoryProvider).getAll();
        final pendingIds = pending.serverIds.toSet();
        servers = allServers
            .where((server) => pendingIds.contains(server.id))
            .toList();
      }
      if (!mounted) return;
      setState(() {
        _pendingRestore = pending;
        _pendingServers = servers;
        _pendingLoaded = true;
        _localRecoveryFailed = false;
        if (interrupted) {
          _status = AppLocalizations.of(context)!.backupRestoreFailed;
        }
      });
    } on Object {
      if (mounted) {
        setState(() {
          _localRecoveryFailed = true;
          _pendingLoaded = true;
          _pendingRestore = null;
          _pendingServers = const [];
        });
      }
      return;
    }
  }

  Future<void> _createBackup() async {
    if (_busy || !_pendingLoaded || _localRecoveryFailed) return;
    final l10n = AppLocalizations.of(context)!;
    final password = await _showBackupPasswordDialog(confirm: true);
    if (password == null || !mounted) return;
    setState(() {
      _busy = true;
      _status = l10n.backupCreating;
    });
    try {
      final service = ref.read(backupServiceProvider);
      final summary = await service.summarizeCurrentData();
      final bytes = await service.create(password);
      final date = DateFormat('yyyy-MM-dd').format(DateTime.now());
      final uri = await FilePicker.saveFile(
        fileName: 'fav-backup-$date.favbackup',
        bytes: bytes,
        dialogTitle: l10n.backupSaveDialogTitle,
      );
      if (!mounted) return;
      setState(() => _status = null);
      if (uri != null) {
        await showDialog<void>(
          context: context,
          builder: (context) => BackupDialog(
            title: l10n.backupCreated,
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.backupRestoreSummary(
                      summary.serverCount,
                      summary.peerCount,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(l10n.backupCreateBody),
                ],
              ),
            ),
            actions: [
              FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(l10n.actionDone),
              ),
            ],
          ),
        );
      }
    } on Object {
      if (mounted) setState(() => _status = l10n.backupCreateFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restoreBackup() async {
    final l10n = AppLocalizations.of(context)!;
    if (_busy) return;
    setState(() {
      _busy = true;
      _status = null;
    });
    try {
      final picked = await FilePicker.pickFile(
        dialogTitle: l10n.backupChooseDialogTitle,
        type: FileType.custom,
        allowedExtensions: const ['favbackup'],
      );
      if (picked == null || !mounted) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      final password = await _showBackupPasswordDialog(confirm: false);
      if (password == null || !mounted) return;

      setState(() => _status = l10n.backupReading);
      final service = ref.read(backupServiceProvider);
      final summary = await service.inspect(bytes, password);
      if (!mounted) return;
      final options = await showDialog<RestoreOptions>(
        context: context,
        barrierDismissible: false,
        builder: (context) => RestoreReviewDialog(
          summary: summary,
          interrupted: service.interruptedRestore,
        ),
      );
      if (options == null || !mounted) {
        if (mounted) setState(() => _status = null);
        return;
      }
      setState(() => _status = l10n.backupRestoring);
      await service.restore(
        bytes,
        password,
        rotateSshKeys: options.rotateSshKeys,
        revokePeers: options.revokePeers,
      );
      if (!mounted) return;
      ref
        ..invalidate(preferencesControllerProvider)
        ..invalidate(serverListControllerProvider);
      final servers = await ref.read(serverRepositoryProvider).getAll();
      if (!mounted) return;
      final outcomes = await _verifyServers(servers, options);
      if (!mounted) return;
      await _showRestoreResults(outcomes, summary: summary);
      if (mounted) context.go(serverListRoute);
    } on Object {
      if (mounted) setState(() => _status = l10n.backupRestoreFailed);
    } finally {
      if (mounted) await _refreshPendingState();
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showRestoreResults(
    List<_ServerOutcome> outcomes, {
    BackupSummary? summary,
  }) {
    return showDialog<void>(
      context: context,
      builder: (context) {
        // Restoring preferences can switch languages during verification.
        final t = AppLocalizations.of(context)!;
        return BackupDialog(
          title: t.backupRestoreResultTitle,
          content: Text(
            [
              if (summary != null)
                t.backupRestoreSummary(summary.serverCount, summary.peerCount),
              for (final outcome in outcomes)
                if (outcome.verified)
                  t.backupServerVerified(outcome.label)
                else
                  t.backupServerPending(outcome.label),
            ].join('\n'),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: Text(t.actionDone),
            ),
          ],
        );
      },
    );
  }

  Future<void> _resumeRestore() async {
    if (_busy) return;
    final t = AppLocalizations.of(context)!;
    setState(() {
      _busy = true;
      _status = t.backupReading;
    });
    try {
      await _refreshPendingState();
      if (!mounted) return;
      final pending = _pendingRestore;
      final servers = _pendingServers;
      if (_localRecoveryFailed || pending == null || servers.isEmpty) {
        setState(
          () => _status = _localRecoveryFailed ? null : t.backupRestoreFailed,
        );
        return;
      }
      final outcomes = await _verifyServers(servers, (
        rotateSshKeys: pending.rotateSshKeys,
        revokePeers: pending.revokePeers,
      ));
      if (!mounted) return;
      await _showRestoreResults(outcomes);
      if (!mounted) return;
      setState(() => _status = null);
      await _refreshPendingState();
    } on Object {
      if (mounted) {
        setState(
          () => _status = AppLocalizations.of(context)!.backupRestoreFailed,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<List<_ServerOutcome>> _verifyServers(
    List<Server> servers,
    RestoreOptions options,
  ) async {
    final operations = ref.read(restoreServerServiceProvider);
    final outcomes = <_ServerOutcome>[];
    for (var index = 0; index < servers.length; index++) {
      final server = servers[index];
      if (!mounted) break;
      setState(
        () => _status = AppLocalizations.of(
          context,
        )!.backupVerifyingServer(server.label, index + 1, servers.length),
      );
      String? password;
      final needsLoginPassword = server.sshKeyId == null;
      final needsSudoPassword =
          options.revokePeers && server.username != 'root';
      if (needsLoginPassword || needsSudoPassword) {
        password = await showPasswordPrompt(context, server.label);
        if (password == null) {
          outcomes.add((label: server.label, verified: false));
          continue;
        }
      }
      try {
        await operations.verify(server, password: password);
        if (options.rotateSshKeys) {
          await operations.rotateFavourKey(server);
        }
        if (options.revokePeers) {
          await operations.revokeRestoredPeers(
            server,
            sudoPassword: password ?? '',
          );
        }
        if (!mounted) break;
        await ref
            .read(backupServiceProvider)
            .completeOnlineRestoreFor(server.id);
        outcomes.add((label: server.label, verified: true));
      } on Object {
        outcomes.add((label: server.label, verified: false));
      }
    }
    if (mounted) {
      await ref.read(serverListControllerProvider.notifier).refresh();
    }
    return outcomes;
  }

  Future<String?> _showBackupPasswordDialog({required bool confirm}) {
    return showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _BackupPasswordDialog(confirm: confirm),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cannotRestore =
        _localRecoveryFailed ||
        ref.read(backupServiceProvider).hasRestorableData;
    final pending = _pendingRestore;
    final create = PrimaryButton(
      label: l10n.backupCreateAction,
      icon: Icons.lock_outline,
      onPressed: _busy || !_pendingLoaded || _localRecoveryFailed
          ? null
          : _createBackup,
    );
    final aboutBackup = AppGroup(
      children: [
        _BackupDetail(
          icon: Icons.inventory_2_outlined,
          title: l10n.backupCreateSection,
          body: l10n.backupCreateBody,
        ),
        _BackupDetail(
          icon: Icons.phone_android_outlined,
          title: l10n.backupSingleDevice,
          body: l10n.backupMultiDeviceWarning,
        ),
      ],
    );
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: ResponsiveAppBar(
          title: l10n.backupTitle,
          maxContentWidth: AppSizes.contentMaxWidth,
        ),
        body: AppPageBody(
          action: pending == null
              ? create
              : PrimaryButton(
                  label: l10n.backupResumeAction,
                  icon: Icons.sync_outlined,
                  onPressed: _busy || _pendingServers.isEmpty
                      ? null
                      : _resumeRestore,
                ),
          children: [
            if (pending == null)
              AppFeatureHeader(
                icon: Icons.lock_outline,
                title: l10n.backupSection,
                subtitle: l10n.backupSettingsSubtitle,
              )
            else
              AppFeatureHeader(
                icon: Icons.schedule_outlined,
                title:
                    '${l10n.backupPendingServersTitle} · '
                    '${pending.serverIds.length}',
                subtitle: l10n.backupResumeBody,
              ),
            if (!_pendingLoaded || _busy) ...[
              const SizedBox(height: AppSpacing.md),
              const LinearProgressIndicator(),
            ],
            if (_status case final status?) ...[
              const SizedBox(height: AppSpacing.md),
              Semantics(liveRegion: true, child: Text(status)),
            ],
            const SizedBox(height: AppSpacing.lg),
            if (pending == null) ...[
              aboutBackup,
              const SizedBox(height: AppSpacing.xl),
              SectionHeader(label: l10n.backupRestoreSection),
              const SizedBox(height: AppSpacing.md),
              if (_pendingLoaded && cannotRestore)
                AppBanner(
                  variant: _localRecoveryFailed
                      ? AppBannerVariant.danger
                      : AppBannerVariant.warning,
                  icon: Icons.info_outline,
                  message: _localRecoveryFailed
                      ? l10n.backupRecoveryFailed
                      : l10n.backupEmptyAppRequired,
                )
              else
                Text(l10n.backupRestoreBody),
              const SizedBox(height: AppSpacing.md),
              _NetworkRequirement(message: l10n.backupInternetWarning),
              const SizedBox(height: AppSpacing.lg),
              if (_pendingLoaded)
                OutlinedButton.icon(
                  onPressed: _busy || cannotRestore ? null : _restoreBackup,
                  icon: const Icon(Icons.folder_open_outlined),
                  label: Text(l10n.backupChooseDialogTitle),
                ),
            ] else ...[
              if (pending.rotateSshKeys || pending.revokePeers) ...[
                SectionHeader(label: l10n.backupSecurityOptions),
                const SizedBox(height: AppSpacing.md),
                if (pending.rotateSshKeys)
                  AppGroup(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.key_outlined),
                        title: Text(l10n.backupRotateKeysTitle),
                        subtitle: Text(l10n.backupRotateKeysBody),
                      ),
                    ],
                  ),
                if (pending.revokePeers) ...[
                  const SizedBox(height: AppSpacing.sm),
                  AppBanner(
                    variant: AppBannerVariant.danger,
                    icon: Icons.warning_amber,
                    title: l10n.backupRevokePeersTitle,
                    message: l10n.backupRevokePeersBody,
                  ),
                ],
              ],
              const SizedBox(height: AppSpacing.md),
              if (_pendingServers.isNotEmpty)
                AppGroup(
                  children: [
                    for (final server in _pendingServers)
                      ListTile(
                        leading: const Icon(Icons.dns_outlined),
                        title: Text(server.label),
                      ),
                  ],
                ),
              if (_pendingServers.length < pending.serverIds.length) ...[
                const SizedBox(height: AppSpacing.sm),
                AppBanner(
                  icon: Icons.warning_amber,
                  variant: AppBannerVariant.danger,
                  message: l10n.backupMissingServer,
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              _NetworkRequirement(message: l10n.backupInternetWarning),
              const SizedBox(height: AppSpacing.xl),
              aboutBackup,
              const SizedBox(height: AppSpacing.md),
              create,
            ],
          ],
        ),
      ),
    );
  }
}

class _BackupDetail extends StatelessWidget {
  const _BackupDetail({
    required this.icon,
    required this.title,
    required this.body,
  });
  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => ExpansionTile(
    leading: Icon(icon),
    title: Text(title),
    childrenPadding: const EdgeInsets.fromLTRB(
      AppSpacing.lg,
      0,
      AppSpacing.lg,
      AppSpacing.lg,
    ),
    children: [Text(body)],
  );
}

class _NetworkRequirement extends StatelessWidget {
  const _NetworkRequirement({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(
        Icons.wifi_outlined,
        color: Theme.of(context).colorScheme.primary,
        size: AppSizes.statusIcon,
      ),
      const SizedBox(width: AppSpacing.sm),
      Expanded(
        child: Text(message, style: Theme.of(context).textTheme.bodyMedium),
      ),
    ],
  );
}

class _BackupPasswordDialog extends StatefulWidget {
  const _BackupPasswordDialog({required this.confirm});

  final bool confirm;

  @override
  State<_BackupPasswordDialog> createState() => _BackupPasswordDialogState();
}

class _BackupPasswordDialogState extends State<_BackupPasswordDialog> {
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  String? _error;

  void _validateLive() {
    final l10n = AppLocalizations.of(context)!;
    String? error;
    if (_password.text.isNotEmpty && _password.text.length < 12) {
      error = l10n.backupPasswordTooShort;
    } else if (widget.confirm &&
        _confirmation.text.isNotEmpty &&
        _password.text != _confirmation.text) {
      error = l10n.backupPasswordMismatch;
    }
    if (_error != error) setState(() => _error = error);
  }

  @override
  void dispose() {
    _password
      ..clear()
      ..dispose();
    _confirmation
      ..clear()
      ..dispose();
    super.dispose();
  }

  void _submit() {
    final l10n = AppLocalizations.of(context)!;
    if (_password.text.length < 12) {
      setState(() => _error = l10n.backupPasswordTooShort);
      return;
    }
    if (widget.confirm && _password.text != _confirmation.text) {
      setState(() => _error = l10n.backupPasswordMismatch);
      return;
    }
    Navigator.of(context).pop(_password.text);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return BackupDialog(
      title: widget.confirm
          ? l10n.backupPasswordCreateTitle
          : l10n.backupPasswordTitle,
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.confirm
                  ? l10n.backupPasswordBody
                  : l10n.backupPasswordUnlockBody,
            ),
            const SizedBox(height: AppSpacing.lg),
            AppTextField(
              label: l10n.fieldPassword,
              controller: _password,
              obscureText: true,
              autofocus: true,
              onChanged: (_) => _validateLive(),
              onFieldSubmitted: widget.confirm ? null : (_) => _submit(),
            ),
            if (widget.confirm) ...[
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                label: l10n.backupPasswordConfirm,
                controller: _confirmation,
                obscureText: true,
                onChanged: (_) => _validateLive(),
                onFieldSubmitted: (_) => _submit(),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.actionCancel),
        ),
        FilledButton(onPressed: _submit, child: Text(l10n.actionContinue)),
      ],
    );
  }
}
