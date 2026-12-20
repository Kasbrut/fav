FAV 1.1.0 adds server maintenance and an encrypted event log.

- Review WireGuard and supporting package upgrades from server details. Refresh APT indexes, inspect the exact versions and confirm installation separately. The optional system-wide scope resets after each operation.
- Check **Last operation** after losing SSH. The server continues the update independently. Check the result before rebooting, which clears the record.
- Filter local errors, warnings and installation steps in **Settings → Event log**. Preview entries before sharing an unencrypted ZIP.
- Review customized installer scripts when their bundled originals change. New installations and reinstalls support Debian 12 and 13 and Ubuntu 24.04 and 26.04.
- Provisioning preserves installed package versions. FAV also preserves locally customized Fail2ban SSH jail files.

Package maintenance requires systemd, python3-apt and administrator access. Schedule a maintenance window and back up your server. Updates can interrupt SSH or other services. FAV does not reboot the server or roll back package upgrades.

New profiles route IPv6 through the tunnel when FAV verifies a delegated prefix and return path. Otherwise the server blocks tunneled IPv6. Check routing and kill-switch behavior in your WireGuard client.

Google Play and GitHub APKs use different signing keys. To switch channels, export an encrypted FAV backup, uninstall the current app, install the app from the new channel and restore the backup.
