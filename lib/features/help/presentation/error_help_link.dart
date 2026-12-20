import 'dart:async';

import 'package:fav/core/errors/app_exception.dart';
import 'package:fav/core/errors/error_messages.dart';
import 'package:fav/features/help/application/recent_errors_provider.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Reports a failure once, when it occurs. Help navigation is read-only.
void showErrorSnackBar(BuildContext context, WidgetRef ref, ErrorCode code) {
  unawaited(ref.read(recentErrorsProvider.notifier).record(code));
  final l10n = AppLocalizations.of(context)!;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(localizedErrorMessage(l10n, code)),
      action: SnackBarAction(
        label: l10n.helpSnackBarAction,
        onPressed: () => _pushErrorHelp(context, code),
      ),
    ),
  );
}

void _pushErrorHelp(BuildContext context, ErrorCode code) {
  if (context.mounted) unawaited(context.push('/help/errors/${code.id}'));
}

/// Inline button shown under an error message block, deep-linking to the
/// troubleshooting card for [code].
class ErrorHelpButton extends StatelessWidget {
  /// Creates the help button.
  const ErrorHelpButton({required this.code, super.key});

  /// The error code to deep-link to.
  final ErrorCode code;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return TextButton.icon(
      onPressed: () => _pushErrorHelp(context, code),
      icon: const Icon(Icons.info_outline, size: 18),
      label: Text(l10n.helpMoreInfoButton),
    );
  }
}
