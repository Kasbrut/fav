import 'package:fav/core/theme/app_dimens.dart';
import 'package:fav/core/utils/validators.dart';
import 'package:fav/core/widgets/app_adaptive_dialog.dart';
import 'package:fav/core/widgets/app_feature_header.dart';
import 'package:fav/core/widgets/app_text_field.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Shows a rename dialog seeded with [currentLabel].
///
/// Returns the validated new label, or `null` when the user cancels.
Future<String?> showPeerRenameDialog({
  required BuildContext context,
  required String currentLabel,
}) {
  return showDialog<String>(
    context: context,
    builder: (context) => _PeerRenameDialog(currentLabel: currentLabel),
  );
}

class _PeerRenameDialog extends StatefulWidget {
  const _PeerRenameDialog({required this.currentLabel});
  final String currentLabel;

  @override
  State<_PeerRenameDialog> createState() => _PeerRenameDialogState();
}

class _PeerRenameDialogState extends State<_PeerRenameDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.currentLabel,
  );
  bool _invalid = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final value = _controller.text.trim();
    if (!isValidPeerLabel(value)) {
      setState(() => _invalid = true);
      return;
    }
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AppAdaptiveDialog(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppFeatureHeader(
              icon: Icons.drive_file_rename_outline,
              title: l10n.peerRenameDialogTitle,
              subtitle: widget.currentLabel,
            ),
            const SizedBox(height: AppSpacing.lg),
            AppTextField(
              controller: _controller,
              label: l10n.addPeerLabelLabel,
              autofocus: true,
              helper: _invalid
                  ? Semantics(
                      liveRegion: true,
                      child: Text(
                        l10n.errPeerLabelInvalid,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    )
                  : null,
              onChanged: (_) {
                if (_invalid) setState(() => _invalid = false);
              },
              onFieldSubmitted: (_) => _submit(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.actionCancel),
        ),
        FilledButton(onPressed: _submit, child: Text(l10n.actionConfirm)),
      ],
    );
  }
}
