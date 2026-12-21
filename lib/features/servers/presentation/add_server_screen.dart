import 'dart:async';

import 'package:fav/core/router/app_router.dart';
import 'package:fav/core/theme/app_dimens.dart';
import 'package:fav/core/utils/validators.dart';
import 'package:fav/core/widgets/app_page_body.dart';
import 'package:fav/core/widgets/app_text_field.dart';
import 'package:fav/core/widgets/primary_button.dart';
import 'package:fav/core/widgets/secondary_button.dart';
import 'package:fav/features/help/presentation/error_help_link.dart';
import 'package:fav/features/install/application/install_form_controller.dart';
import 'package:fav/features/install/domain/ssh_client.dart';
import 'package:fav/features/install/presentation/install_credentials.dart';
import 'package:fav/features/install/presentation/install_launch.dart';
import 'package:fav/features/install/presentation/install_options_tile.dart';
import 'package:fav/features/servers/application/add_server_controller.dart';
import 'package:fav/features/servers/domain/host_key_fingerprint.dart';
import 'package:fav/features/servers/domain/server.dart';
import 'package:fav/features/servers/presentation/widgets/host_key_dialog.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Screen to add a server and start its installation (spec §6.1).
class AddServerScreen extends ConsumerStatefulWidget {
  /// Creates the add-server screen.
  const AddServerScreen({this.retryServer, super.key});

  /// Server whose failed provisioning is being retried.
  final Server? retryServer;

  @override
  ConsumerState<AddServerScreen> createState() => _AddServerScreenState();
}

class _AddServerScreenState extends ConsumerState<AddServerScreen> {
  final _formKey = GlobalKey<FormState>();
  final _label = TextEditingController();
  final _host = TextEditingController();
  final _port = TextEditingController(text: '22');
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _newUsername = TextEditingController();
  final _newPassword = TextEditingController();
  final _confirmPassword = TextEditingController();
  late bool _connectionLocked;

  @override
  void initState() {
    super.initState();
    final retryServer = widget.retryServer;
    _connectionLocked = retryServer != null;
    if (retryServer != null) {
      _label.text = retryServer.label;
      _host.text = retryServer.host;
      _port.text = retryServer.sshPort.toString();
      _username.text = retryServer.username;
    }
    _username.addListener(_onFieldsChanged);
    _newPassword.addListener(_onFieldsChanged);
  }

  @override
  void dispose() {
    _username.removeListener(_onFieldsChanged);
    _newPassword.removeListener(_onFieldsChanged);
    _label.dispose();
    _host.dispose();
    _port.dispose();
    _username.dispose();
    _newUsername.dispose();
    // Best-effort: drop the password text before releasing the controllers.
    for (final controller in [_password, _newPassword, _confirmPassword]) {
      controller
        ..clear()
        ..dispose();
    }
    super.dispose();
  }

  void _onFieldsChanged() => setState(() {});

  bool get _isRootLogin => _username.text.trim() == 'root';

  Future<void> _submit() async {
    if (!validateInstallForm(
      context,
      form: _formKey.currentState,
      isRootLogin: _isRootLogin,
      newPassword: _newPassword.text,
    )) {
      return;
    }
    // Drop the field focus before opening the host-key dialog. Otherwise
    // Flutter restores the previously focused field when the dialog closes
    // and the software keyboard reappears behind the loading state.
    FocusManager.instance.primaryFocus?.unfocus();
    await ref
        .read(addServerControllerProvider.notifier)
        .submit(
          label: _label.text.trim(),
          params: SshConnectionParams(
            host: _host.text.trim(),
            port: int.parse(_port.text.trim()),
            username: _username.text.trim(),
            password: _password.text,
          ),
        );
  }

  Future<void> _handleHostKey(
    HostKeyFingerprint fingerprint, {
    required bool previouslyTrusted,
  }) async {
    final controller = ref.read(addServerControllerProvider.notifier);
    final trusted = await showHostKeyDialog(
      context,
      fingerprint,
      previouslyTrusted: previouslyTrusted,
    );
    if (!mounted) return;
    FocusManager.instance.primaryFocus?.unfocus();
    if (trusted ?? false) {
      await controller.confirmHostKey();
      await _submit();
    } else {
      controller.cancelHostKey();
    }
  }

  void _startInstall(Server server) {
    launchInstall(
      context,
      ref,
      server: server,
      sshPassword: _password.text,
      newUsername: _newUsername.text,
      newPassword: _newPassword.text,
    );
  }

  void _onStateChanged(AddServerState? previous, AddServerState next) {
    switch (next) {
      case AddServerHostKeyPending(
        :final fingerprint,
        :final previouslyTrusted,
      ):
        unawaited(
          _handleHostKey(fingerprint, previouslyTrusted: previouslyTrusted),
        );
      case AddServerSuccess(:final server):
        _startInstall(server);
      case AddServerFailure(:final code):
        showErrorSnackBar(context, ref, code);
      case AddServerEditing():
      case AddServerConnecting():
      case AddServerProbing():
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(addServerControllerProvider);
    // Keep the advanced-options provider alive across the Advanced screen.
    ref
      ..watch(installFormProvider)
      ..listen(addServerControllerProvider, _onStateChanged);

    final busy = state.isBusy;

    return Scaffold(
      appBar: AppBar(
        leading: widget.retryServer == null
            ? null
            : IconButton(
                tooltip: l10n.actionBackToServers,
                icon: const Icon(Icons.arrow_back),
                onPressed: () => context.go(serverListRoute),
              ),
        title: Text(l10n.addServerTitle),
      ),
      body: AbsorbPointer(
        absorbing: busy,
        child: Form(
          key: _formKey,
          child: AppPageBody(
            action: PrimaryButton(
              label: l10n.actionConnectInstall,
              icon: Icons.arrow_forward,
              onPressed: busy ? null : _submit,
              isLoading: busy,
            ),
            children: [
              if (_connectionLocked) ...[
                SecondaryButton(
                  label: l10n.actionEditConnection,
                  icon: Icons.edit_outlined,
                  onPressed: () => setState(() => _connectionLocked = false),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              AppTextField(
                label: l10n.fieldServerName,
                controller: _label,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                validator: (value) => isValidServerLabel(value?.trim() ?? '')
                    ? null
                    : l10n.validationServerName,
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                label: l10n.fieldHost,
                controller: _host,
                enabled: !_connectionLocked,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                validator: (value) => isValidHostOrIp(value?.trim() ?? '')
                    ? null
                    : l10n.validationHost,
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                label: l10n.fieldSshPort,
                controller: _port,
                enabled: !_connectionLocked,
                keyboardType: TextInputType.number,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                validator: (value) => isValidPort(value?.trim() ?? '')
                    ? null
                    : l10n.validationPort,
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                label: l10n.fieldUsername,
                controller: _username,
                enabled: !_connectionLocked,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                validator: (value) => isValidLoginUsername(value?.trim() ?? '')
                    ? null
                    : l10n.validationUsername,
              ),
              const SizedBox(height: AppSpacing.md),
              InstallCredentials(
                password: _password,
                isRootLogin: _isRootLogin,
                newUsername: _newUsername,
                newPassword: _newPassword,
                confirmPassword: _confirmPassword,
              ),
              const SizedBox(height: AppSpacing.lg),
              const InstallOptionsTile(),
            ],
          ),
        ),
      ),
    );
  }
}
