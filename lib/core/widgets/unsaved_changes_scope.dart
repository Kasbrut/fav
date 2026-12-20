import 'package:fav/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Protects an editable route from accidental Back navigation.
///
/// Explicit saves and discards can still pop the route directly. A Back
/// gesture while saving waits for the operation to finish on this screen.
class UnsavedChangesScope extends StatelessWidget {
  /// [description] identifies the unsaved work without displaying its content.
  const UnsavedChangesScope({
    required this.dirty,
    required this.description,
    required this.child,
    this.saving = false,
    super.key,
  });

  /// Whether this route would lose changes on exit.
  final bool dirty;

  /// Whether a write is in progress.
  final bool saving;

  /// Description or file name shown in the confirmation.
  final String description;

  /// Screen containing the editor.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !dirty && !saving,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || saving || !dirty) return;
        final t = AppLocalizations.of(context)!;
        final scheme = Theme.of(context).colorScheme;
        final discard = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(t.discardChangesTitle),
            content: Text(description),
            scrollable: true,
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(t.actionKeepEditing),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: scheme.error,
                  foregroundColor: scheme.onError,
                ),
                onPressed: () => Navigator.pop(context, true),
                child: Text(t.actionDiscard),
              ),
            ],
          ),
        );
        if (discard == true &&
            context.mounted &&
            ModalRoute.of(context)?.isCurrent == true) {
          Navigator.pop(context);
        }
      },
      child: child,
    );
  }
}
