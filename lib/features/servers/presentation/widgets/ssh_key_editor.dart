import 'package:fav/core/crypto/ssh_public_key.dart';
import 'package:fav/core/theme/app_dimens.dart';
import 'package:fav/core/utils/validators.dart';
import 'package:fav/core/widgets/app_group.dart';
import 'package:fav/core/widgets/monospace_text.dart';
import 'package:fav/core/widgets/secondary_button.dart';
import 'package:fav/features/servers/data/ssh_key_file_importer.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// A card listing the user's SSH public keys with add/remove affordances.
///
/// Presentation-only: the host wires [onAdd] and [onRemove] to either an
/// in-memory list (the advanced install form) or a live SSH operation (the
/// server detail screen). Keys are normalized OpenSSH `authorized_keys` lines.
class SshKeyListCard extends StatelessWidget {
  /// Creates an [SshKeyListCard].
  const SshKeyListCard({
    required this.keys,
    required this.onAdd,
    required this.onRemove,
    this.busy = false,
    super.key,
  });

  /// The keys currently configured (normalized `authorized_keys` lines).
  final List<String> keys;

  /// Called when the user asks to add a key.
  final VoidCallback onAdd;

  /// Called when the user removes [key].
  final void Function(String key) onRemove;

  /// Whether an operation is in flight; disables the buttons.
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (keys.isEmpty)
          AppGroup(
            children: [
              ListTile(
                leading: const Icon(Icons.key_outlined),
                title: Text(l10n.sshKeysEmpty),
              ),
            ],
          )
        else
          AppGroup(
            children: [
              for (final key in keys)
                _SshKeyRow(
                  line: key,
                  onRemove: busy ? null : () => onRemove(key),
                ),
            ],
          ),
        const SizedBox(height: AppSpacing.sm),
        SecondaryButton(
          onPressed: busy ? null : onAdd,
          icon: Icons.add,
          label: l10n.actionAddSshKey,
        ),
      ],
    );
  }
}

/// One key row: type, optional comment and fingerprint, with a delete button.
class _SshKeyRow extends StatelessWidget {
  const _SshKeyRow({required this.line, required this.onRemove});

  final String line;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final parsed = SshPublicKey.tryParse(line);
    final title = parsed == null
        ? line
        : (parsed.comment.isEmpty ? parsed.algorithm : parsed.comment);
    final subtitle = parsed?.fingerprint ?? '';
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        children: [
          Icon(Icons.key, color: theme.colorScheme.primary),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleSmall,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xs),
                  MonospaceText(
                    subtitle,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            onPressed: onRemove,
            color: theme.colorScheme.error,
            icon: const Icon(Icons.delete_outline),
            tooltip: l10n.actionRemove,
          ),
        ],
      ),
    );
  }
}

/// Shows the add-key dialog and returns the normalized `authorized_keys` line
/// the user entered (by paste or file import), or `null` when cancelled.
Future<String?> showAddSshKeyDialog(BuildContext context) {
  return showDialog<String>(
    context: context,
    builder: (context) => const _AddSshKeyDialog(),
  );
}

class _AddSshKeyDialog extends ConsumerStatefulWidget {
  const _AddSshKeyDialog();

  @override
  ConsumerState<_AddSshKeyDialog> createState() => _AddSshKeyDialogState();
}

class _AddSshKeyDialogState extends ConsumerState<_AddSshKeyDialog> {
  final _formKey = GlobalKey<FormState>();
  final _controller = TextEditingController();
  String? _importError;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _import() async {
    final l10n = AppLocalizations.of(context)!;
    try {
      final content = await ref.read(sshKeyFileImporterProvider)();
      if (content == null || !mounted) {
        return;
      }
      setState(() {
        _controller.text = content.trim();
        _importError = null;
      });
      // Surface invalid imported files immediately rather than only on submit.
      _formKey.currentState?.validate();
    } on Object {
      if (mounted) {
        setState(() => _importError = l10n.sshKeyImportFailed);
      }
    }
  }

  void _submit() {
    if (_formKey.currentState?.validate() ?? false) {
      // Normalize before returning so storage and the server see one canonical
      // line regardless of the surrounding whitespace the user pasted.
      final parsed = SshPublicKey.tryParse(_controller.text);
      Navigator.of(context).pop(parsed?.line);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      scrollable: true,
      icon: const Icon(Icons.key_outlined),
      constraints: const BoxConstraints(maxWidth: AppSizes.dialogMaxWidth),
      title: Text(l10n.sshKeyAddTitle),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextFormField(
              controller: _controller,
              autofocus: true,
              autocorrect: false,
              enableSuggestions: false,
              minLines: 2,
              maxLines: 5,
              decoration: InputDecoration(
                labelText: l10n.sshKeyFieldLabel,
                hintText: l10n.sshKeyFieldHint,
                errorText: _importError,
              ),
              validator: (value) => isValidSshPublicKey(value?.trim() ?? '')
                  ? null
                  : l10n.validationSshPublicKey,
              autovalidateMode: AutovalidateMode.onUserInteraction,
            ),
            const SizedBox(height: AppSpacing.sm),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _import,
                icon: const Icon(Icons.upload_file, size: 18),
                label: Text(l10n.actionImportFromFile),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.actionCancel),
        ),
        FilledButton(onPressed: _submit, child: Text(l10n.actionAdd)),
      ],
    );
  }
}
