# User guide

FAV provisions a server over SSH. It does not run a VPN tunnel on your device;
use a WireGuard client to import and activate the profiles it generates.

## Updating FAV

Create an [encrypted backup](#backup-and-restore) before updating. Keep it
outside the app and make sure you have the password. For an ordinary update,
use the same distribution channel and leave the installed app in place.

Google Play and GitHub APKs use different signing keys. If you have to switch
channels, save your backup **before** uninstalling. Install the other build,
then restore into the empty app. A development build with the `.dev` suffix
keeps separate data and cannot test an in-place Play update.

## Before installation

For a new installation or reinstall, use Debian 12 or 13, or Ubuntu 24.04
or 26.04. Use a dedicated machine with kernel 5.6+, systemd, Bash and APT.
FAV checks the distribution ID and release before installation.
Use an actively maintained distribution and validate it on a disposable server
before relying on it. Containers without kernel WireGuard/network privileges
and non-systemd systems are outside the supported setup.

Have the server address, SSH port, username, password and provider console
available. A non-root user needs sudo access. Initial onboarding uses a
password; importing an existing SSH private key is not supported. User key
uploads are **public keys**. Keep their private counterparts outside FAV so
you can administer the server independently.

Allow the SSH TCP port and WireGuard UDP port through provider and host
firewalls. FAV adds iptables NAT/forwarding rules but does not replace UFW,
nftables policies or provider firewall rules. Avoid hosts running Docker,
other VPNs or unrelated services: installation and teardown affect shared
network configuration.

## Install and connect

1. Add the server, then compare the SSH host-key fingerprint against a trusted
   source such as the provider console before accepting it. A later mismatch
   is blocked; investigate it rather than accepting a new key blindly.
2. Start installation from the server screen. Review management-user creation
   and the advanced settings. Defaults are UDP 51820, `wg0`, `10.13.13.0/24`,
   MTU 1420, DNS `1.1.1.1, 1.0.0.1`, monitoring on and SSH hardening off.
3. Optionally provide your own SSH public keys. If enabling hardening, verify
   independent console/key access first. FAV verifies the management key before
   disabling root/password SSH login and configures fail2ban for the SSH port.
4. Wait for the detached installer to finish. If the app closes or connectivity
   changes, reopen it and use run recovery. A password may be needed again for
   sudo. Remote completion alone does not prove post-install hardening finished;
   inspect the app's reported outcome.
5. Import the first generated profile into a WireGuard client, or add more peers
   from the server detail screen. Use QR from another screen, or save/import the
   `.conf` file on the same device. Use a distinct peer for each device.
6. Activate the tunnel and verify connectivity, DNS and the public IPv4 address.
   Perform the IPv6/client checks below on the device that imports the profile.
   Reboot the server and verify that the tunnel still works before relying on it.

The IPv4 subnet must be a canonical `/24` ending in `.0/24`; `.1` belongs to
the server and `.2`–`.254` to peers. Avoid overlap with the server or client
LAN. IPv6 literals are accepted as public endpoints.

## Custom installer scripts

Open **Settings → Edit installer scripts** to inspect a module before running
it. Leave the defaults in place unless you need to change what runs on the
server. A customization can run with administrator privileges.

For example, on Debian 13 the installer first looks for a Debian 13 override,
then a Debian override, then a shared override. If none exists it uses the
bundled script. Removing a scoped override restores inheritance, so check the
source shown in the editor before running the installer again.

After an app update or restore, compare any flagged changes with the current
original. Approve only changes you understand or discard the override.
**Restore all originals** removes every script customization. Export a backup
first if you may want to keep them.

## IPv6 policy and client limits

New v2 profiles always include the IPv4 and IPv6 default routes
(`0.0.0.0/0`, `::/0`) and one IPv4 `/32` plus one IPv6 `/128` for the client.
There is no FAV bypass option and no mode selector. FAV automatically selects:

- **Routed:** native IPv6 only after FAV verifies a provider-delegated eligible
  `/64` and a return path to a configured external IPv6 target. A WAN IPv6
  address, router advertisement, on-link prefix or IPv6 endpoint is not enough.
- **Blocked:** when that evidence is absent, unavailable or inconclusive, FAV
  retains a per-installation ULA prefix, captures IPv6 in the tunnel and the
  server rejects forwarded tunnel IPv6. This is intentional failure of IPv6
  Internet traffic, not a direct-IPv6 fallback. If local IPv6 cannot support
  even this capture configuration, provisioning fails rather than producing an
  IPv4-only success profile.

The app can verify the v2 server configuration and the profile it generates.
It cannot verify routes after another app imports the file, infer protection
from a handshake, or guarantee that all OS, LAN or system traffic follows the
default routes. The app's “imported” indication is a user declaration, not a
technical client check. A profile and handshake also do not provide a permanent
kill switch or protection after the VPN/client is stopped.

Choose instructions for the **destination client**, which may differ from the
device running FAV. On Android, WireGuard's Android VPN settings can offer
Always-on VPN and “Block connections without VPN”; enable them only if present
and validate the result on the target Android version. For iOS/iPadOS, macOS,
Windows and Linux, FAV has not verified a portable kill-switch configuration:
follow the client/OS documentation and test it yourself. Before treating a
setup as protected, test routed and blocked profiles with controlled endpoints
and packet capture across the target networks, roaming and a stopped tunnel.

## Profiles, peers and monitoring

A profile contains private key material. QR, clipboard, file export and sharing
all disclose it to their recipient. Do not attach profiles or QR screenshots
to GitHub issues. Revoke a peer if its profile is exposed or its device is lost.
Renaming a peer changes its label; revocation removes its server access.

Monitoring infers online status from WireGuard handshakes and traffic counters;
it is not proof that a user is present. The agent runs periodically, and history
is retained for seven days. Monitoring data includes peer/network metadata.

The SSH terminal uses the same host-key verification and credentials as other
operations. Commands run with the privileges of the connected account; changes
made manually are not automatically tracked or reversed by FAV.

## Server updates

On a supported server with a managed installation, **Refresh system info**
checks the installed versions against local APT indexes. **Preview system
upgrades** simulates a broader update using those same indexes. Neither
action downloads new indexes. A missing or old timestamp means the app
cannot tell how current the information is.

Plan a maintenance window, back up the server and keep independent console
access available. Shared packages such as sudo can affect SSH and other
services. The server needs systemd, the Python APT bindings (`python3-apt`),
and root or sudo access.

1. Open **Manage updates**. Leave **Entire system** off for the installed
   WireGuard tools and supporting packages used by FAV. This includes
   Fail2ban when FAV hardening is enabled. The wider scope applies once.
2. Select **Prepare plan** to refresh the server's APT indexes and calculate
   upgrades. Review the server, scope and version changes. Cancelling leaves
   the indexes refreshed without installing packages. Upgrades requiring
   new packages or removals may be held back or block the plan.
3. Choose **Install updates** within ten minutes. FAV checks the plan again
   under lock. If the versions or operations change, prepare a new plan.
4. Closing the window or losing SSH leaves the server task running. Open
   **Manage updates → Last operation** to check progress. Only the latest
   operation is available and the record expires on server reboot. If the
   outcome is uncertain, check APT, dpkg and service health before retrying.
5. Verify SSH and traffic from a connected peer. Arrange a manual reboot if
   requested. FAV does not reboot the server or roll back package upgrades.

## Removal, reset and recovery

Removing a server can also remove its services and reopen SSH. Remote cleanup
stops the WireGuard unit and removes its configuration/keys, monitor, firewall
rules, forwarding drop-in and FAV fail2ban jail. Packages and the management
account remain installed. Reloading sysctl does not necessarily reset a runtime
forwarding value if no remaining configuration specifies it. SSH reopening is
optional and changes the server's authentication policy.

FAV removes its deployed SSH public key last. The anti-lockout check uses the
access paths recorded in the app; it cannot prove that an external private key
or password is still available. Test your independent access yourself.

If remote cleanup fails, retry (entering the password again), or remove locally.
Local-only removal does not stop the remote VPN. Local deletion is best-effort
for related credentials; use a full factory reset to erase all app data.

A factory reset deletes all local servers, profiles, keys, preferences and run
history. It does not revoke peers, restore remote SSH configuration or stop the
server.

## Backup and restore

1. Open **Settings → Backup and restore → Create encrypted backup**. Choose
   a password and save the `.favbackup` file somewhere you can access from
   another device. Store the password separately.
2. On the destination, open **Backup and restore** in an empty installation.
   Choose the file, enter its password and review the restore options. FAV
   cannot merge two installations.
3. For an ordinary move, keep existing keys and peers. If a device was lost,
   consider replacing the FAV SSH keys. Revoking all peers also disconnects
   your other devices. You will need to create and import new profiles.
4. Check the results for each server. An offline server stays pending. Return
   to **Backup and restore** when it is reachable to finish verification.
   Keep the original backup until you have tested access from the new device.

The file contains server records, pinned fingerprints, FAV SSH keys, peer
profiles, custom scripts and transferable settings. Login passwords, app lock,
diagnostics and monitoring history are excluded. Re-enable app lock on the new
device if needed. Avoid managing the same installation from two copies of FAV.

## Interrupted installations

Installation can leave protected run files after a connection failure. These
live under `/opt/wg-installer/`, `/var/lib/wg-installer/` and
`/var/log/wg-installer/`. Inspect run state before manually cleaning them up;
do not delete an active run. Server configuration and keys are under
`/etc/wireguard/`. Never paste their contents into public reports.

## Event log and issue reports

In **Settings → Event log**, filter errors and warnings or inspect installer
steps. The encrypted journal retains up to seven days of events within a
10 MiB budget. Raw SSH output is excluded. Preview the selected entries
before saving a ZIP. The exported ZIP is unencrypted and can reveal timestamps
and error codes. Clearing the log leaves exported copies on disk.

For a public issue, start with the app version, steps to reproduce and the
error code. Leave out login details, server addresses and private keys. Avoid
attaching backups, WireGuard profiles or QR codes. Review the report and any
files separately, especially when using custom scripts.

## Troubleshooting

Use Help → Error codes for the specific error, and review diagnostics before
using Report a problem. For a connectivity failure check the server address,
SSH/UDP ports, host and provider firewall rules, and the client's IPv4/IPv6
routing. A blocked IPv6 profile is expected not to reach the IPv6 Internet
through the server. For a startup storage failure use the recovery screen only after
considering the consequences of erasing local credentials. Security reports
belong in the private channel described in [SECURITY.md](../SECURITY.md).
