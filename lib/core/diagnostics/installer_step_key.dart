/// Canonical ordered list of installation step keys (mirrors `common.sh`).
const List<String> kRunStepKeys = [
  'probe',
  'install_pkgs',
  'network_probe',
  'create_user',
  'deploy_app_key',
  'deploy_user_keys',
  'generate_keys',
  'write_server_conf',
  'firewall_guard',
  'enable_forwarding',
  'firewall',
  'start_service',
  'hardening',
  'health_check',
  'finalize',
];

/// A validated installer step, never a remote label or arbitrary string.
final class InstallerStepKey {
  const InstallerStepKey._(this.value);

  /// The canonical wire identifier.
  final String value;

  /// Accept only keys from the shared installer catalogue.
  static InstallerStepKey? parse(String value) =>
      kRunStepKeys.contains(value) ? InstallerStepKey._(value) : null;
}
