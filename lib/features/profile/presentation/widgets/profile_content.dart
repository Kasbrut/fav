import 'package:fav/core/router/app_router.dart';
import 'package:fav/core/sharing/profile_share_service.dart';
import 'package:fav/core/theme/app_dimens.dart';
import 'package:fav/core/utils/wireguard_tunnel_name.dart';
import 'package:fav/core/widgets/app_card.dart';
import 'package:fav/core/widgets/app_feature_header.dart';
import 'package:fav/core/widgets/app_group.dart';
import 'package:fav/core/widgets/app_page_body.dart';
import 'package:fav/core/widgets/code_block.dart';
import 'package:fav/core/widgets/detail_row.dart';
import 'package:fav/core/widgets/empty_state.dart';
import 'package:fav/core/widgets/primary_button.dart';
import 'package:fav/core/widgets/qr_container.dart';
import 'package:fav/core/widgets/secondary_button.dart';
import 'package:fav/core/widgets/section_header.dart';
import 'package:fav/features/monitoring/presentation/client_live_status_banner.dart';
import 'package:fav/features/profile/application/client_profile_provider.dart';
import 'package:fav/features/profile/presentation/widgets/ipv6_profile_status.dart';
import 'package:fav/features/servers/application/server_list_controller.dart';
import 'package:fav/features/servers/domain/wireguard_installation.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Shared export session for a server profile or an individual peer.
/// The caller keys this widget by identity so changing profiles resets the UI.
class ProfileContent extends ConsumerStatefulWidget {
  /// Displays the validated profile and its export actions.
  const ProfileContent({
    required this.serverId,
    required this.bundle,
    required super.key,
    this.peerLabel,
  });

  /// Server whose network and live status are displayed.
  final String serverId;

  /// Validated configuration from the appropriate repository.
  final AsyncValue<ClientProfileBundle?> bundle;

  /// Current peer label for the suggested tunnel name, if applicable.
  final String? peerLabel;

  @override
  ConsumerState<ProfileContent> createState() => _ProfileContentState();
}

class _ProfileContentState extends ConsumerState<ProfileContent> {
  bool _confExpanded = false;
  bool _profileExported = false;
  bool _clientImportDeclared = false;

  Future<void> _copy(String content) async {
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(profileShareServiceProvider).copyProfile(content);
    } on Object {
      if (mounted) _showExportError();
      return;
    }
    if (!mounted) {
      return;
    }
    messenger.showSnackBar(AppPageBody.feedback(context, l10n.profileCopied));
    setState(() => _profileExported = true);
  }

  void _showExportError() {
    ScaffoldMessenger.of(context).showSnackBar(
      AppPageBody.feedback(
        context,
        AppLocalizations.of(context)!.profileExportFailed,
      ),
    );
  }

  Rect _shareOrigin() {
    final box = context.findRenderObject()! as RenderBox;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  Future<void> _share(String content) async {
    final l10n = AppLocalizations.of(context)!;
    try {
      final shared = await ref
          .read(profileShareServiceProvider)
          .shareProfile(
            content: content,
            subject: l10n.profileShareSubject,
            sharePositionOrigin: _shareOrigin(),
          );
      if (mounted && shared) setState(() => _profileExported = true);
    } on Object {
      if (mounted) _showExportError();
    }
  }

  Future<void> _save(String content) async {
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    // The WireGuard apps use the file name as the tunnel name and reject
    // anything over 15 chars or outside their charset, so derive a valid name
    // from the server label rather than the (too long) server UUID.
    try {
      final servers = await ref.read(serverListControllerProvider.future);
      final serverLabel =
          servers.where((s) => s.id == widget.serverId).firstOrNull?.label ??
          '';
      if (!mounted) {
        return;
      }
      final saved = await ref
          .read(profileShareServiceProvider)
          .saveProfile(
            suggestedName: wireguardConfFileName(
              serverLabel: serverLabel,
              peerLabel: widget.peerLabel,
            ),
            content: content,
          );
      if (!mounted || saved == null) {
        return;
      }
      messenger.showSnackBar(AppPageBody.feedback(context, l10n.profileSaved));
      setState(() => _profileExported = true);
    } on Object {
      if (mounted) _showExportError();
    }
  }

  Future<void> _showInstructions() async {
    final declared = await context.push<bool>(
      importInstructionsPath(widget.serverId),
    );
    if (mounted && declared == true) {
      setState(() => _clientImportDeclared = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final server = ref
        .watch(serverListControllerProvider)
        .value
        ?.where((server) => server.id == widget.serverId)
        .firstOrNull;
    return widget.bundle.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      // Route async failures through a localized, generic message — never
      // dump the raw exception (it could end up carrying conf snippets in
      // a future parser change).
      error: (error, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Text(l10n.profileLoadFailed, textAlign: TextAlign.center),
        ),
      ),
      data: (bundle) => bundle == null
          ? EmptyState(
              icon: Icons.vpn_key_off,
              title: l10n.profileNoneSavedTitle,
              message: l10n.profileNoneSavedBody,
            )
          : _buildProfile(
              bundle,
              server?.installation?.network,
              widget.peerLabel ?? server?.label ?? l10n.profileTitle,
            ),
    );
  }

  Widget _buildProfile(
    ClientProfileBundle bundle,
    NetworkConfiguration? network,
    String label,
  ) {
    final (:rawConf, :profile) = bundle;
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return AppPageBody(
      action: PrimaryButton(
        label: l10n.actionSave,
        icon: Icons.save_alt,
        onPressed: () => _save(rawConf),
      ),
      secondaryAction: SecondaryButton(
        label: l10n.actionShare,
        icon: Icons.ios_share,
        onPressed: () => _share(rawConf),
      ),
      children: [
        AppFeatureHeader(
          icon: Icons.shield_outlined,
          title: label,
          subtitle: profile.address,
        ),
        const SizedBox(height: AppSpacing.md),
        // M15-T6: live banner driven by the monitoring agent — replaces
        // the static "VPN active" hint. Polls only while this screen is in
        // foreground (Riverpod autoDispose).
        ClientLiveStatusBanner(
          serverId: widget.serverId,
          clientPublicKey: profile.clientPublicKey,
        ),
        const SizedBox(height: AppSpacing.lg),
        Center(child: QrContainer(data: rawConf, size: 232)),
        const SizedBox(height: AppSpacing.sm),
        Text(
          l10n.profileScanToImport,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        AppGroup(
          children: [
            ListTile(
              leading: const Icon(Icons.menu_book_outlined),
              title: Text(l10n.actionShowImportInstructions),
              trailing: const Icon(Icons.chevron_right),
              onTap: _showInstructions,
            ),
            ListTile(
              leading: const Icon(Icons.copy_outlined),
              title: Text(l10n.actionCopy),
              onTap: () => _copy(rawConf),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        Ipv6ProfileStatus(
          network: network,
          profileExported: _profileExported,
          clientImportDeclared: _clientImportDeclared,
        ),
        const SizedBox(height: AppSpacing.lg),
        SectionHeader(label: l10n.profileSectionDetails),
        const SizedBox(height: AppSpacing.sm),
        AppCard(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DetailRow(label: l10n.profileEndpoint, value: profile.endpoint),
              DetailRow(label: l10n.profileAddress, value: profile.address),
              DetailRow(
                label: l10n.profileDns,
                value: profile.dns.isEmpty ? '—' : profile.dns.join(', '),
              ),
              DetailRow(
                label: l10n.profileAllowedIps,
                value: profile.allowedIps.isEmpty
                    ? '—'
                    : profile.allowedIps.join(', '),
              ),
              DetailRow(label: l10n.profileMtu, value: '${profile.mtu}'),
              if (profile.persistentKeepalive != null)
                DetailRow(
                  label: l10n.profileKeepalive,
                  value: l10n.profileKeepaliveSeconds(
                    profile.persistentKeepalive!,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        SectionHeader(label: l10n.profileConfHeading),
        const SizedBox(height: AppSpacing.sm),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: () => setState(() => _confExpanded = !_confExpanded),
            icon: Icon(
              _confExpanded ? Icons.expand_less : Icons.expand_more,
              size: 18,
            ),
            label: Text(
              _confExpanded ? l10n.profileHideConf : l10n.profileShowConf,
            ),
          ),
        ),
        if (_confExpanded) ...[
          const SizedBox(height: AppSpacing.sm),
          // Non-selectable: stops the OS text-selection context menu (long
          // press → "Share with…", "Translate", clipboard managers) from
          // exfiltrating the private key behind the audited Share/Save/Copy
          // buttons. The legitimate flows go through `ProfileShareService`.
          CodeBlock(content: rawConf, selectable: false),
        ],
      ],
    );
  }
}
