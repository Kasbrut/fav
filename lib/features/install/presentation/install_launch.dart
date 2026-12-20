import 'dart:async';

import 'package:fav/core/router/app_router.dart';
import 'package:fav/core/utils/password_strength.dart';
import 'package:fav/features/install/application/install_controller.dart';
import 'package:fav/features/install/application/install_form_controller.dart';
import 'package:fav/features/install/domain/new_user_spec.dart';
import 'package:fav/features/servers/domain/server.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Validate credentials before connecting or starting an existing server.
bool validateInstallForm(
  BuildContext context, {
  required FormState? form,
  required bool isRootLogin,
  required String newPassword,
}) {
  if (!(form?.validate() ?? false)) return false;
  if (!isRootLogin ||
      evaluatePasswordStrength(newPassword) != PasswordStrength.weak) {
    return true;
  }
  final l10n = AppLocalizations.of(context)!;
  ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(l10n.errPasswordTooWeak)));
  return false;
}

/// Hand a validated server to the installer before leaving the form route.
/// Read advanced options while the screen still watches the form provider.
void launchInstall(
  BuildContext context,
  WidgetRef ref, {
  required Server server,
  required String sshPassword,
  required String newUsername,
  required String newPassword,
}) {
  final newUser = server.username == 'root'
      ? NewUserSpec(username: newUsername.trim(), password: newPassword)
      : null;
  unawaited(
    ref
        .read(installControllerProvider.notifier)
        .start(
          server: server,
          options: ref.read(installFormProvider),
          sshPassword: sshPassword,
          newUser: newUser,
        ),
  );
  context.go(installProgressRoute);
}
