import 'package:fav/core/router/app_router.dart';
import 'package:fav/core/theme/app_dimens.dart';
import 'package:fav/core/utils/validators.dart';
import 'package:fav/core/widgets/app_banner.dart';
import 'package:fav/core/widgets/app_group.dart';
import 'package:fav/core/widgets/app_page_body.dart';
import 'package:fav/core/widgets/primary_button.dart';
import 'package:fav/core/widgets/section_header.dart';
import 'package:fav/core/widgets/unsaved_changes_scope.dart';
import 'package:fav/features/install/application/install_form_controller.dart';
import 'package:fav/features/install/domain/advanced_options.dart';
import 'package:fav/features/servers/presentation/widgets/ssh_key_editor.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Screen to edit the advanced WireGuard options (RF-17, spec §9.1).
///
/// Parameters are presented as grouped settings rows (matching the design);
/// tapping a row opens a single-field edit dialog that validates the input.
class AdvancedFormScreen extends ConsumerStatefulWidget {
  /// Creates the advanced options screen.
  const AdvancedFormScreen({super.key});

  @override
  ConsumerState<AdvancedFormScreen> createState() => _AdvancedFormScreenState();
}

class _AdvancedFormScreenState extends ConsumerState<AdvancedFormScreen> {
  late final TextEditingController _wgPort;
  late final TextEditingController _subnet;
  late final TextEditingController _dns;
  late final TextEditingController _mtu;
  late final TextEditingController _interface;
  late final TextEditingController _endpoint;
  late bool _hardening;
  late bool _monitoring;
  late bool _backup;
  late List<String> _userKeys;

  @override
  void initState() {
    super.initState();
    final options = ref.read(installFormProvider);
    _wgPort = TextEditingController(text: '${options.wgPort}');
    _subnet = TextEditingController(text: options.vpnSubnet);
    _dns = TextEditingController(text: options.dns);
    _mtu = TextEditingController(text: '${options.mtu}');
    _interface = TextEditingController(text: options.interfaceName);
    _endpoint = TextEditingController(text: options.publicEndpoint ?? '');
    _hardening = options.enableHardening;
    _monitoring = options.enableMonitoring;
    _backup = options.backupExistingConfig;
    _userKeys = List<String>.of(options.userAuthorizedKeys);
  }

  @override
  void dispose() {
    _wgPort.dispose();
    _subnet.dispose();
    _dns.dispose();
    _mtu.dispose();
    _interface.dispose();
    _endpoint.dispose();
    super.dispose();
  }

  /// Builds the [AdvancedOptions] currently described by the form controls.
  ///
  /// Numeric fields fall back to the saved value if a controller is somehow
  /// empty, so this never throws even though the edit dialogs already validate.
  AdvancedOptions _currentOptions() {
    final saved = ref.read(installFormProvider);
    final endpoint = _endpoint.text.trim();
    return AdvancedOptions(
      wgPort: int.tryParse(_wgPort.text.trim()) ?? saved.wgPort,
      vpnSubnet: _subnet.text.trim(),
      dns: _dns.text.trim(),
      mtu: int.tryParse(_mtu.text.trim()) ?? saved.mtu,
      interfaceName: _interface.text.trim(),
      publicEndpoint: endpoint.isEmpty ? null : endpoint,
      enableHardening: _hardening,
      enableMonitoring: _monitoring,
      backupExistingConfig: _backup,
      userAuthorizedKeys: _userKeys,
    );
  }

  void _save(AppLocalizations l10n) {
    ref.read(installFormProvider.notifier).options = _currentOptions();
    // The messenger lives above this route, so the confirmation stays visible
    // after we pop back to the previous screen.
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(AppPageBody.feedback(context, l10n.advancedOptionsSaved));
    context.pop();
  }

  Future<void> _confirmRestoreDefaults(AppLocalizations l10n) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.restoreDefaultsConfirmTitle),
        content: Text(l10n.restoreDefaultsConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.actionCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.actionRestoreDefaults),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    const defaults = AdvancedOptions();
    setState(() {
      _wgPort.text = '${defaults.wgPort}';
      _subnet.text = defaults.vpnSubnet;
      _dns.text = defaults.dns;
      _mtu.text = '${defaults.mtu}';
      _interface.text = defaults.interfaceName;
      _endpoint.text = '';
      _hardening = defaults.enableHardening;
      _monitoring = defaults.enableMonitoring;
      _backup = defaults.backupExistingConfig;
      _userKeys = List<String>.of(defaults.userAuthorizedKeys);
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(AppPageBody.feedback(context, l10n.restoreDefaultsDone));
  }

  /// Opens a single-field edit dialog and writes the validated value back
  /// into [controller]. Editing is gated by [validator], so the values held
  /// by the controllers stay valid without a screen-wide form.
  Future<void> _editField({
    required String title,
    required TextEditingController controller,
    required FormFieldValidator<String> validator,
    TextInputType? keyboardType,
    String? initialValue,
    String? suffixText,
    String Function(String)? resultTransform,
  }) async {
    final result = await showDialog<String>(
      context: context,
      builder: (context) => _EditFieldDialog(
        title: title,
        initialValue: initialValue ?? controller.text,
        validator: validator,
        keyboardType: keyboardType,
        suffixText: suffixText,
      ),
    );
    if (result != null && mounted) {
      setState(() => controller.text = resultTransform?.call(result) ?? result);
    }
  }

  /// Opens the add-key dialog and appends the result to the in-memory list.
  /// No SSH here — the keys are deployed during the install run by
  /// `26_deploy_user_keys`.
  Future<void> _addKey(AppLocalizations l10n) async {
    final line = await showAddSshKeyDialog(context);
    if (line == null || !mounted) {
      return;
    }
    if (_userKeys.contains(line)) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.sshKeyDuplicate)));
      return;
    }
    setState(() => _userKeys = [..._userKeys, line]);
  }

  void _removeKey(String line) {
    setState(() => _userKeys = _userKeys.where((k) => k != line).toList());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final endpoint = _endpoint.text.trim();
    final saved = ref.watch(installFormProvider);
    final isDirty = _currentOptions() != saved;
    return UnsavedChangesScope(
      dirty: isDirty,
      description: l10n.discardChangesBody,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.advancedFormTitle),
          actions: [
            IconButton(
              tooltip: l10n.actionRestoreDefaults,
              icon: const Icon(Icons.restore),
              onPressed: () => _confirmRestoreDefaults(l10n),
            ),
          ],
        ),
        body: AppPageBody(
          action: PrimaryButton(
            label: l10n.actionSave,
            icon: Icons.check,
            onPressed: () => _save(l10n),
          ),
          children: [
            SectionHeader(
              label: l10n.advancedSectionWireguard,
              hint: l10n.advancedSectionWireguardHint,
            ),
            const SizedBox(height: AppSpacing.sm),
            AppGroup(
              children: [
                _SettingRow(
                  icon: Icons.device_hub,
                  label: l10n.fieldWgPort,
                  value: _wgPort.text,
                  onTap: () => _editField(
                    title: l10n.fieldWgPort,
                    controller: _wgPort,
                    keyboardType: TextInputType.number,
                    validator: (value) => isValidPort(value?.trim() ?? '')
                        ? null
                        : l10n.validationPort,
                  ),
                ),
                _SettingRow(
                  icon: Icons.shield_outlined,
                  label: l10n.fieldVpnSubnet,
                  value: _subnet.text,
                  onTap: () => _editField(
                    title: l10n.fieldVpnSubnet,
                    controller: _subnet,
                    initialValue: _subnet.text.replaceFirst('/24', ''),
                    suffixText: '/24',
                    resultTransform: (value) => '$value/24',
                    validator: (value) =>
                        isValidVpnSubnet('${value?.trim() ?? ''}/24')
                        ? null
                        : l10n.validationSubnet,
                  ),
                ),
                _SettingRow(
                  icon: Icons.public,
                  label: l10n.fieldDns,
                  value: _dns.text,
                  onTap: () => _editField(
                    title: l10n.fieldDns,
                    controller: _dns,
                    validator: (value) => isValidDnsList(value?.trim() ?? '')
                        ? null
                        : l10n.validationDns,
                  ),
                ),
                _SettingRow(
                  icon: Icons.tune,
                  label: l10n.fieldMtu,
                  value: _mtu.text,
                  onTap: () => _editField(
                    title: l10n.fieldMtu,
                    controller: _mtu,
                    keyboardType: TextInputType.number,
                    validator: (value) =>
                        isValidFullTunnelMtu(value?.trim() ?? '')
                        ? null
                        : l10n.validationMtu,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            SectionHeader(
              label: l10n.advancedSectionNetwork,
              hint: l10n.advancedSectionNetworkHint,
            ),
            const SizedBox(height: AppSpacing.sm),
            AppGroup(
              children: [
                _SettingRow(
                  icon: Icons.terminal,
                  label: l10n.fieldInterfaceName,
                  value: _interface.text,
                  onTap: () => _editField(
                    title: l10n.fieldInterfaceName,
                    controller: _interface,
                    validator: (value) =>
                        isValidInterfaceName(value?.trim() ?? '')
                        ? null
                        : l10n.validationInterfaceName,
                  ),
                ),
                _SettingRow(
                  icon: Icons.link,
                  label: l10n.fieldPublicEndpoint,
                  value: endpoint.isEmpty ? l10n.valueNotSet : endpoint,
                  muted: endpoint.isEmpty,
                  onTap: () => _editField(
                    title: l10n.fieldPublicEndpoint,
                    controller: _endpoint,
                    validator: (value) {
                      final text = value?.trim() ?? '';
                      return text.isEmpty || isValidHostOrIp(text)
                          ? null
                          : l10n.validationPublicEndpoint;
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            SectionHeader(
              label: l10n.advancedSectionOptions,
              hint: l10n.advancedSectionOptionsHint,
            ),
            const SizedBox(height: AppSpacing.sm),
            AppGroup(
              children: [
                SwitchListTile(
                  title: Text(l10n.fieldEnableHardening),
                  subtitle: Text(l10n.fieldEnableHardeningDescription),
                  value: _hardening,
                  onChanged: (value) => setState(() => _hardening = value),
                ),
                SwitchListTile(
                  title: Text(l10n.fieldEnableMonitoring),
                  subtitle: Text(l10n.fieldEnableMonitoringDescription),
                  value: _monitoring,
                  onChanged: (value) => setState(() => _monitoring = value),
                ),
                SwitchListTile(
                  title: Text(l10n.fieldBackupConfig),
                  subtitle: Text(l10n.fieldBackupConfigDescription),
                  value: _backup,
                  onChanged: (value) => setState(() => _backup = value),
                ),
              ],
            ),
            // Hardening changes how the user logs in, so the
            // lockout-protection promise (spec §10.2) is shown plainly the
            // moment it is enabled.
            _HardeningNotice(visible: _hardening),
            const SizedBox(height: AppSpacing.lg),
            SectionHeader(
              label: l10n.sshKeysSectionTitle,
              hint: l10n.sshKeysSectionHint,
            ),
            const SizedBox(height: AppSpacing.sm),
            SshKeyListCard(
              keys: _userKeys,
              onAdd: () => _addKey(l10n),
              onRemove: _removeKey,
            ),
          ],
        ),
      ),
    );
  }
}

/// A single-field edit dialog that owns its [TextEditingController].
///
/// The controller is owned (and disposed) by this widget's state rather than
/// the caller, so it is released only after the dialog route is fully gone —
/// avoiding a use-after-dispose during the dialog's exit animation.
class _EditFieldDialog extends StatefulWidget {
  const _EditFieldDialog({
    required this.title,
    required this.initialValue,
    required this.validator,
    this.keyboardType,
    this.suffixText,
  });

  /// The dialog title and edited parameter name.
  final String title;

  /// The value shown when the dialog opens.
  final String initialValue;

  /// Validator that gates confirmation.
  final FormFieldValidator<String> validator;

  /// Keyboard type for the input.
  final TextInputType? keyboardType;

  /// Fixed text rendered after the editable value.
  final String? suffixText;

  @override
  State<_EditFieldDialog> createState() => _EditFieldDialogState();
}

class _EditFieldDialogState extends State<_EditFieldDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState?.validate() ?? false) {
      Navigator.of(context).pop(_controller.text.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(widget.title),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _controller,
          autofocus: true,
          keyboardType: widget.keyboardType,
          decoration: InputDecoration(suffixText: widget.suffixText),
          validator: widget.validator,
          // Re-validate as the user types so the error clears the moment the
          // value becomes valid, matching the add-server form.
          autovalidateMode: AutovalidateMode.onUserInteraction,
          onFieldSubmitted: (_) => _submit(),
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

/// Stacked values remain legible for long DNS lists and endpoints.
class _SettingRow extends StatelessWidget {
  const _SettingRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
    this.muted = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;
  final bool muted;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(icon),
    title: Text(label),
    subtitle: Text(
      value,
      style: muted ? const TextStyle(fontStyle: FontStyle.italic) : null,
    ),
    trailing: const Icon(Icons.edit_outlined, size: AppSizes.statusIcon),
    onTap: onTap,
  );
}

/// A warning callout that explains the anti-lockout guarantees behind SSH
/// hardening (spec §10.2), revealed when the option is enabled.
class _HardeningNotice extends StatelessWidget {
  const _HardeningNotice({required this.visible});

  /// Whether the notice should be shown.
  final bool visible;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    // Honour the OS "reduce motion" setting: animate the reveal otherwise.
    final duration = MediaQuery.of(context).disableAnimations
        ? Duration.zero
        : const Duration(milliseconds: 200);
    return AnimatedSize(
      duration: duration,
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: visible
          ? Padding(
              padding: const EdgeInsets.only(top: AppSpacing.md),
              child: AppBanner(
                variant: AppBannerVariant.warning,
                icon: Icons.gpp_good_outlined,
                title: l10n.advancedHardeningNoticeTitle,
                message: l10n.advancedHardeningNoticeBody,
                action: TextButton.icon(
                  onPressed: () =>
                      context.push(glossaryEntryPath('ssh-hardening')),
                  icon: const Icon(Icons.info_outline, size: 18),
                  label: Text(l10n.advancedHardeningLearnMore),
                ),
              ),
            )
          : const SizedBox(width: double.infinity),
    );
  }
}
