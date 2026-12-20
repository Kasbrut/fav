# Frequently asked questions

## What does a VPN do?

WireGuard encrypts traffic that travels through the tunnel between your device and your server. For example, when you browse through the tunnel on public Wi-Fi, websites see the server’s IP address.

## Why do I need a server? Who can see my traffic?

FAV sets up a VPN on a server you manage. You can use a dedicated server you already have if it meets the requirements. FAV doesn’t provide hosting or a VPN subscription.

The server administrator and hosting provider may see the IP addresses the server connects to. HTTPS protects page contents on the way from the server to the website, too. Sites can still identify you, for example when you sign in.

## How much does it cost?

FAV is free. If you rent a server, check the monthly fee, the cost of a public IP address and the traffic allowance. Some providers charge extra if you go over the limit.

## Does FAV save my server password?

FAV asks for login and `sudo` passwords when needed and doesn’t save them. During installation, FAV creates an SSH key even if you leave hardening off. It keeps the private key in your device’s secure storage for future connections.

## How do I move FAV to a new phone?

On your old phone, open **Settings → Backup and restore**. Create an encrypted backup and transfer the `.favbackup` file securely. Keep its password separately. FAV can’t recover it.

Restore the file in an empty installation of FAV on the new phone and finish checking your servers. Manage them from just one device from then on. Local changes don’t sync. To use the VPN on your new phone, import a profile into WireGuard as well.

## I’ve installed WireGuard on the server. How do I turn on the VPN?

Open the server in FAV and select your peer. On the same device, save the `.conf` profile and import it into the WireGuard app. On another phone, open WireGuard there and scan the QR code shown in FAV.

Turn on the tunnel in WireGuard. Closing FAV won’t disconnect it.

## What changes if I enable SSH hardening?

This setting affects everyone on the server. FAV checks that key-based access works before disabling SSH password login and direct login as `root`. It also sets up fail2ban to limit repeated login attempts.

Make sure everyone who needs access has a working key first. Keep your provider’s recovery console handy in case you lose access.

## How do I remove a server and keep the VPN running?

Open the server menu and choose **Remove server**. You have three options.

- **Disconnect FAV and remove** removes FAV’s SSH key from the server and deletes its local entry. The VPN stays active.
- **Remove VPN & services from the server** also disconnects other devices. You can undo SSH hardening if that option is available.
- **Forget without contacting server** deletes only local data. The VPN and FAV’s SSH key stay on the server.

Before removing FAV’s key, check that you have another way to sign in.

## How can I troubleshoot or report an error?

Search **Help** for the error code, such as [ERR-AUTH-02](help-error://ERR-AUTH-02) for missing administrator privileges. Check **Settings → Event log** to see what happened.

If you still need help, choose **Report a problem** and review the preview. GitHub issues are public. Remove personal details and keep passwords, private keys, QR codes, profiles and backups out of the report. Check any logs you include, too.

## What happens to IPv6 traffic? What if the tunnel stops?

New profiles include default routes for both IPv4 and IPv6. FAV enables IPv6 Internet access only after verifying a return route for a `/64` prefix delegated by your provider. Otherwise, the profile still sends IPv6 through the tunnel and the server blocks it. A public IPv6 address alone isn’t enough.

When the tunnel stops, your device may go back to using its regular connection. On Android, check whether you can enable **Always-on VPN** and **Block connections without VPN** for WireGuard. Test this on your device. FAV can’t verify it for you.

## Can I use one profile on several devices?

Use **Add peer** to create a separate profile for each device. If two devices share a key, the connection can switch between them. Separate profiles also let you revoke access for just one device.

Both the QR code and the `.conf` file contain the peer’s private key. Share them only with the intended device.

## WireGuard is on but I can’t browse. What should I check?

If it’s safe to do so, check that your Internet connection works without the VPN. Turn the tunnel back on and look for the latest [handshake](glossary://handshake) in WireGuard while you try to load a page.

- No recent handshake? Check the server address and UDP port in your profile and the rules on both firewalls. The default port in FAV is 51820.
- Recent handshake? Check that the server can reach the Internet. If IP addresses work but website names don’t, check the DNS settings in your profile.

## I lost my phone. How do I block access?

If you only used WireGuard on that phone, revoke its peer. If you also used FAV, secure access to the server right away. You can remove the lost device’s SSH key from a trusted console.

If you have a backup, you can replace FAV’s SSH keys on reachable servers during restore. **Revoke all existing peers** disconnects other devices too, even those added after the backup. You’ll need new profiles. Follow up separately on servers that were unreachable.

## Which packages will FAV update?

In **Manage updates**, choose **FAV packages only** to limit the plan to packages FAV uses. Other services may depend on them, too. **Entire system** also considers other packages eligible for an upgrade through APT.

Review the packages and versions before confirming. Services may be interrupted. If the server needs a reboot, you’ll need to restart it yourself.
