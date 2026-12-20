import 'package:fav/core/theme/app_dimens.dart';
import 'package:fav/core/widgets/app_adaptive_dialog.dart';
import 'package:fav/core/widgets/app_banner.dart';
import 'package:fav/core/widgets/app_feature_header.dart';
import 'package:fav/features/peers/domain/peer.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Shows a destructive confirm dialog for revoking [peer].
///
/// Returns `true` when the user confirms, `false` (or `null`) otherwise.
Future<bool?> showPeerRevokeConfirmDialog({
  required BuildContext context,
  required Peer peer,
}) {
  final l10n = AppLocalizations.of(context)!;
  return showDialog<bool>(
    context: context,
    builder: (context) => AppAdaptiveDialog(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppFeatureHeader(
              icon: Icons.devices_outlined,
              title: l10n.peerRevokeConfirmTitle,
              subtitle: '${peer.label} · ${peer.address}',
            ),
            const SizedBox(height: AppSpacing.lg),
            AppBanner(
              variant: AppBannerVariant.danger,
              icon: Icons.warning_amber,
              message: l10n.peerRevokeConfirmBody,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.actionCancel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.error,
            foregroundColor: Theme.of(context).colorScheme.onError,
          ),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.peerRevokeConfirmAction),
        ),
      ],
    ),
  );
}
