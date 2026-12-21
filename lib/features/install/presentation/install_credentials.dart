import 'package:fav/core/theme/app_dimens.dart';
import 'package:fav/core/utils/password_strength.dart';
import 'package:fav/core/utils/validators.dart';
import 'package:fav/core/widgets/app_banner.dart';
import 'package:fav/core/widgets/app_text_field.dart';
import 'package:fav/core/widgets/password_strength_bar.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The same password policy and root-user requirements apply to every install.
class InstallCredentials extends StatelessWidget {
  /// The calling form owns and clears all controllers.
  const InstallCredentials({
    required this.password,
    required this.isRootLogin,
    required this.newUsername,
    required this.newPassword,
    required this.confirmPassword,
    super.key,
  });

  /// Login password for this run only.
  final TextEditingController password;

  /// Whether this login requires provisioning a management user.
  final bool isRootLogin;

  /// Name of the new management account.
  final TextEditingController newUsername;

  /// Management account password.
  final TextEditingController newPassword;

  /// Repeated password for validation.
  final TextEditingController confirmPassword;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppTextField(
          label: l10n.fieldPassword,
          controller: password,
          obscureText: true,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          validator: (value) => isValidLoginPassword(value ?? '')
              ? null
              : l10n.validationPassword,
        ),

        const SizedBox(height: AppSpacing.sm),
        Text(
          l10n.passwordPromptHint,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        if (isRootLogin) ...[
          const SizedBox(height: AppSpacing.xl),
          AppBanner(
            variant: AppBannerVariant.warning,
            icon: Icons.warning_amber,
            title: l10n.sectionCreateUser,
            message: l10n.sectionCreateUserHint,
          ),
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            label: l10n.fieldNewUsername,
            controller: newUsername,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            validator: (value) => isValidNewUsername(value?.trim() ?? '')
                ? null
                : l10n.validationNewUsername,
          ),
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            label: l10n.fieldNewPassword,
            controller: newPassword,
            obscureText: true,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            validator: (value) => isValidNewPassword(value ?? '')
                ? null
                : l10n.validationNewPassword,
            // Show strength only after the policy is satisfied.
            helper:
                newPassword.text.isEmpty ||
                    !isValidNewPassword(newPassword.text)
                ? null
                : PasswordStrengthBar(
                    strength: evaluatePasswordStrength(newPassword.text),
                  ),
          ),
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            label: l10n.fieldConfirmPassword,
            controller: confirmPassword,
            obscureText: true,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            validator: (value) => passwordsMatch(newPassword.text, value ?? '')
                ? null
                : l10n.validationConfirmPassword,
          ),
        ],
      ],
    );
  }
}
