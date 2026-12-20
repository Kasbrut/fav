# Your first server

## 1. Choose a server or virtual machine

Dedicate a server to the [VPN](glossary://vpn). If you don’t have one, you can rent a virtual private server (VPS). Choose **Debian 12 or 13** or **Ubuntu 24.04 or 26.04** with systemd, Bash, APT and Linux kernel 5.6 or later. The server needs IPv4 Internet access and must be able to download packages.

Have the public address, [SSH](glossary://ssh) port and login password ready. Use `root` or an account with [sudo](glossary://sudo) privileges. Make sure you can open your provider’s recovery console before you make any changes.

## 2. Check the ports

Check the [firewall](glossary://firewall) rules in both your provider’s dashboard and the server itself. Allow incoming traffic on your chosen WireGuard [UDP port](glossary://udp-port). FAV uses **51820** by default.

You also need to reach the SSH port (usually TCP 22) from your network to manage the server. See **Help → Firewall and port opening** for instructions and provider links.

## 3. Connect FAV to the server

In **Servers**, choose **Add a server**. Give the server a name and enter its address, SSH port, username and password. If you connect as `root`, set up credentials for the new account FAV will use to manage the server.

Check **Advanced options** if you changed the WireGuard port or want to adjust networking, monitoring or SSH hardening. Choose **Connect and install**.

Before you confirm, compare the [SSH fingerprint](glossary://fingerprint) shown in FAV with the one from your provider’s console for the same key type. Stop if they differ or you can’t verify the fingerprint.

## 4. Check the installation result

FAV checks the system and shows the progress of each step. If you lose your connection after the scripts start, they can keep running on the server. Reopen FAV and check the status before trying again. You may need to enter your `sudo` password again.

If you see a UDP port warning, check both firewalls. Installation can succeed even when devices can’t reach the VPN.

## 5. Turn on the VPN in WireGuard

Open the first [peer](glossary://peer) created during installation. For each additional device, choose **Add peer**.

- On the same device, save the `.conf` profile and import it into the WireGuard app.
- On another phone, open WireGuard there and scan the QR code shown in FAV.

Keep both the file and the code private. They contain the peer’s private key. Turn on the tunnel in WireGuard and check that you can browse.

## IPv6 and VPN interruptions

New profiles route both IPv4 and IPv6 through the tunnel. FAV enables IPv6 Internet access only after verifying a return route for a `/64` prefix delegated by your provider. Otherwise, it assigns a unique local IPv6 address (ULA) and the server blocks that traffic.

A recent [handshake](glossary://handshake) means the peers communicated. It doesn’t tell you whether all traffic goes through the VPN. Check what happens if the tunnel drops. On Android, look for **Always-on VPN** and **Block connections without VPN**. On other systems, check the client and firewall settings.
