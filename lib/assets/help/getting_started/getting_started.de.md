# Dein erster Server

## 1. Server vorbereiten

Verwende einen eigenen Server nur für FAV und WireGuard, etwa einen gemieteten virtuellen Server (VPS). FAV ändert die Netzwerkkonfiguration und kann den SSH-Zugang einschränken. Auf demselben Server sollten deshalb keine anderen Dienste laufen, auf die du angewiesen bist.

Für dein [VPN](glossary://vpn) unterstützt FAV Debian 12 und 13 sowie Ubuntu 24.04 und 26.04. Du brauchst die öffentliche Adresse, den SSH-Port, den Benutzernamen und das Passwort. Melde dich als root oder mit einem Konto mit sudo-Rechten an. Prüfe vorab, ob du über die Konsole deines Anbieters auf den Server zugreifen kannst.

## 2. WireGuard-Port freigeben

WireGuard empfängt Verbindungen über einen [UDP-Port](glossary://udp-port). FAV schlägt **51820** vor. Erlaube eingehenden UDP-Verkehr für diesen Port in der [Firewall](glossary://firewall) deines Anbieters und gegebenenfalls auf dem Server. Wenn du einen anderen Port wählst, trage ihn auch in FAV ein.

SSH verwendet einen eigenen TCP-Port, meist 22. Lass den Zugang für deine IP-Adresse offen. Weitere Hinweise findest du in der Hilfe unter **Firewall und Portfreigabe**.

## 3. Server zu FAV hinzufügen

Wähle **Server → Server hinzufügen**. Gib die Zugangsdaten ein. Bei der Anmeldung als root fragt FAV zusätzlich nach einem neuen Verwaltungskonto. Prüfe unter **Erweiterte Optionen** den WireGuard-Port und die gewünschten Funktionen. Wähle **Verbinden und installieren**.

Beim ersten Verbindungsaufbau über [SSH](glossary://ssh) zeigt FAV den [Fingerabdruck](glossary://fingerprint) des Serverschlüssels an. Vergleiche ihn mit dem Wert in der Konsole deines Anbieters. Bestätige nur, wenn beide übereinstimmen. FAV speichert den bestätigten Fingerabdruck und warnt dich bei Änderungen.

## 4. Installation verfolgen

FAV prüft den Server und startet die Installation. Sobald sie auf dem Server läuft, kann sie auch bei einer Verbindungsunterbrechung weiterlaufen. Öffne FAV erneut, um den Status zu prüfen. Für sudo musst du dein Passwort eventuell noch einmal eingeben.

Lies die Hinweise am Ende der Installation. Prüfe insbesondere, ob der WireGuard-Port erreichbar ist und ob du dich weiterhin per SSH anmelden kannst.

## 5. Erstes Gerät verbinden

FAV erstellt bei der Installation das erste Profil. Öffne es in FAV. Speichere für dieses Gerät die `.conf`-Datei und importiere sie in der WireGuard-App. Auf einem anderen Gerät kannst du mit WireGuard stattdessen den QR-Code aus dem Profil scannen.

Datei und QR-Code enthalten den privaten Schlüssel. Gib sie nicht weiter. Aktiviere den Tunnel in WireGuard und prüfe die Verbindung. Für jedes weitere Gerät wählst du in den Serverdetails **Peer hinzufügen**.

## IPv6 und Schutz bei Verbindungsabbruch

Neue Profile leiten IPv4 und IPv6 in den Tunnel. IPv6 funktioniert darüber nur, wenn FAV ein vom Anbieter zugewiesenes `/64`-Netz und den Rückweg geprüft hat. Andernfalls verwendet der Tunnel lokale IPv6-Adressen (ULA) und der Server weist den IPv6-Verkehr ab.

Weder der Import noch ein Handshake belegen, dass der gesamte Verkehr durch das VPN läuft. Prüfe auf dem Zielgerät, welche Routen aktiv sind und was passiert, wenn der Tunnel stoppt. Unter Android kannst du, falls verfügbar, ein durchgehend aktives VPN einrichten und Verbindungen ohne VPN blockieren. Teste diese Einstellungen auf dem Gerät.
