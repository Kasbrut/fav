## FAV 1.1.0

- Find servers, peers and connection history in the redesigned interface. The Help section now includes searchable FAQs and troubleshooting in all ten languages.
- Review available package updates on a managed server. FAV starts with the packages it uses. You can include the entire system for one operation. Check the proposed versions before confirming.
- Filter the encrypted event log in Settings. Preview the selected entries before saving a ZIP. The exported file is unencrypted and may reveal timestamps and error codes.
- Customize installer modules for a distribution or a specific release. Check overrides when the bundled scripts change. New installations and reinstalls support Debian 12 and 13 and Ubuntu 24.04 and 26.04.
- Restore backups from earlier releases, including older single-peer profiles. Return to pending servers when they are reachable again. Android file replacement now handles shorter files correctly.

### Before updating

Save an encrypted backup in **Settings → Backup and restore**. Keep the password in a safe place. For a normal update, install through your current channel and keep the app installed. Switching between Google Play and a GitHub APK may require a backup, uninstall and restore because the signing keys differ.

Server maintenance requires administrator access, systemd and python3-apt. Schedule downtime and keep console access available. If SSH disconnects, check **Last operation** before retrying or rebooting. FAV cannot roll back package upgrades.

New profiles route IPv6 through the tunnel when FAV verifies a delegated prefix and return path. Otherwise the server blocks tunneled IPv6. Verify routing, DNS and kill-switch settings in your WireGuard client.
