#!/usr/bin/env bash
# Module 80 — hardening: optional SSH hardening (spec §10.3, RF-18).
#
# When ENABLE_HARDENING=true the orchestrator runs this module. It installs
# fail2ban with an SSH jail. It does NOT toggle PasswordAuthentication in
# sshd_config — that change requires verifying key-based login first, which
# can only be done from a separate app-driven SSH session
# (see disable_password_auth.sh).
#
# The Ed25519 public key deployment used to live here; it moved to module
# `25_deploy_app_key.sh` in M15-T1 so every installation provisions the
# app's SSH key, regardless of whether hardening is requested. This module
# is now opt-in (ENABLE_HARDENING flag).

run_hardening() {
  _check_fail2ban_jail
  _install_fail2ban
  _write_fail2ban_jail
  _enable_fail2ban
  log 'Hardening done'
}

# Installs fail2ban via apt; idempotent. Uses the `apt_get` wrapper from
# common.sh so a concurrent `apt-daily-upgrade.service` (which systemd
# fires shortly after the install_pkgs step finishes) cannot fail the
# hardening run by holding the dpkg lock for a few seconds.
_install_fail2ban() {
  export DEBIAN_FRONTEND=noninteractive
  log 'Installing fail2ban'
  # Provision missing tools without requesting upgrades of existing ones.
  apt_get install --no-upgrade --no-remove -y -qq fail2ban
}

# Never replace administrator policy, even when it uses the default name.
_check_fail2ban_jail() {
  local target=${WG_ROOT:-}/etc/fail2ban/jail.d/sshd.local
  if [[ -e $target || -L $target ]] && ! fav_owns_sshd_jail "$target"; then
    log 'Existing custom fail2ban SSH jail, refusing to overwrite'
    return 1
  fi
}

_write_fail2ban_jail() {
  local target=${WG_ROOT:-}/etc/fail2ban/jail.d/sshd.local tmp
  mkdir -p "$(dirname "$target")"
  _check_fail2ban_jail
  tmp=$(mktemp "$target.XXXXXX")
  fav_sshd_jail "${SSH_PORT:-22}" >"$tmp"
  chmod 644 "$tmp"
  mv -f "$tmp" "$target"
}

# Enables and (re)starts fail2ban; idempotent.
_enable_fail2ban() {
  log 'Enabling fail2ban'
  systemctl enable fail2ban
  systemctl restart fail2ban
}
