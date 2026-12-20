import 'package:fav/core/theme/app_dimens.dart';
import 'package:fav/core/widgets/expandable_details.dart';
import 'package:fav/core/widgets/section_header.dart';
import 'package:fav/features/settings/application/backup_service.dart';
import 'package:fav/features/settings/presentation/widgets/backup_dialog.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Online recovery actions selected for this backup.
typedef RestoreOptions = ({bool rotateSshKeys, bool revokePeers});

/// Reviews the inspected file before any local or remote writes.
class RestoreReviewDialog extends StatefulWidget {
  /// Creates a review from a decrypted summary and any previous choices.
  const RestoreReviewDialog({
    required this.summary,
    this.interrupted,
    super.key,
  });

  /// Contents of the file, independent of the current server state.
  final BackupSummary summary;

  /// Choices from an interrupted local import.
  final PendingRestore? interrupted;

  @override
  State<RestoreReviewDialog> createState() => _RestoreReviewDialogState();
}

class _RestoreReviewDialogState extends State<RestoreReviewDialog> {
  late bool _rotate =
      widget.summary.serverCount > 0 &&
      (widget.interrupted?.rotateSshKeys ?? false);
  late bool _revoke =
      widget.summary.serverCount > 0 &&
      (widget.interrupted?.revokePeers ?? false);
  bool _confirmedHere = false;

  Future<bool> _confirmRevocation() async {
    final t = AppLocalizations.of(context)!;
    final first = await showDialog<bool>(
      context: context,
      builder: (context) => BackupDialog(
        title: t.backupRevokeConfirmTitle,
        content: Text(t.backupRevokeConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(t.actionCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(t.actionContinue),
          ),
        ],
      ),
    );
    if (first != true || !mounted) return false;
    var matches = false;
    final second = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => BackupDialog(
          title: t.backupRevokeFinalTitle,
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t.backupRevokeFinalBody(t.backupRevokeWord)),
              const SizedBox(height: AppSpacing.md),
              Semantics(
                label: t.backupRevokeFinalBody(t.backupRevokeWord),
                textField: true,
                child: TextField(
                  autofocus: true,
                  autocorrect: false,
                  enableSuggestions: false,
                  onChanged: (value) => setDialogState(
                    () => matches = value.trim() == t.backupRevokeWord,
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(t.actionCancel),
            ),
            FilledButton(
              onPressed: matches ? () => Navigator.pop(context, true) : null,
              child: Text(t.backupRevokeAction),
            ),
          ],
        ),
      ),
    );
    return second == true;
  }

  Future<void> _selectRevoke(bool? selected) async {
    final revoke = selected == true && await _confirmRevocation();
    if (mounted) {
      setState(() {
        _revoke = revoke;
        _confirmedHere = revoke;
      });
    }
  }

  Future<void> _submit() async {
    // A retry can open a different file. Retain the previous selection, but
    // require explicit consent for the servers in the file being reviewed.
    if (_revoke && !_confirmedHere && !await _confirmRevocation()) return;
    if (!mounted) return;
    Navigator.pop(context, (rotateSshKeys: _rotate, revokePeers: _revoke));
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final summary = widget.summary;
    final hasServers = summary.serverCount > 0;
    final date = summary.createdAt.toLocal();
    final local = MaterialLocalizations.of(context);
    final time = local.formatTimeOfDay(
      TimeOfDay.fromDateTime(date),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
    return BackupDialog(
      review: true,
      title: t.backupRestoreConfirmTitle,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: colors.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(AppRadii.card),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.inventory_2_outlined, color: colors.primary),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        '${local.formatShortDate(date)} · $time',
                        style: theme.textTheme.labelLarge,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  t.backupRestoreSummary(
                    summary.serverCount,
                    summary.peerCount,
                  ),
                  style: theme.textTheme.titleMedium,
                ),
                if (hasServers) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(t.backupRemotePeersUnknown),
                ],
              ],
            ),
          ),
          if (hasServers) ...[
            const SizedBox(height: AppSpacing.lg),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.wifi_outlined,
                  size: AppSizes.statusIcon,
                  color: colors.primary,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(child: Text(t.backupInternetWarning)),
              ],
            ),
          ],
          ExpandableDetails(
            title: t.backupSingleDevice,
            children: [Text(t.backupMultiDeviceWarning)],
          ),
          if (hasServers) ...[
            const SizedBox(height: AppSpacing.md),
            SectionHeader(label: t.backupSecurityOptions),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _rotate,
              onChanged: (value) => setState(() => _rotate = value),
              title: Text(
                t.backupRotateKeysTitle,
                style: theme.textTheme.titleMedium,
              ),
            ),
            Text(t.backupRotateKeysBody),
            const SizedBox(height: AppSpacing.lg),
            const Divider(),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _revoke,
              onChanged: _selectRevoke,
              title: Text(
                t.backupRevokePeersTitle,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: colors.error,
                ),
              ),
            ),
            Text(t.backupRevokePeersBody),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.actionCancel),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(
            _revoke ? t.backupRestoreAndRevoke : t.backupRestoreAction,
          ),
        ),
      ],
    );
  }
}
