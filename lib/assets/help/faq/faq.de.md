# Häufige Fragen

## Was macht ein VPN?

Ein VPN leitet Daten durch einen verschlüsselten Tunnel von deinem Gerät zu einem Server. Besuchst du darüber eine Website, sieht sie in der Regel die IP-Adresse des Servers.

## Warum brauche ich einen eigenen Server?

FAV richtet WireGuard auf einem Server ein, den du selbst verwaltest. FAV stellt dir keinen Server zur Verfügung. Du entscheidest, wo er steht und welche Geräte sich verbinden dürfen.

Der Hosting-Anbieter und Personen mit Zugriff auf den Server können unter anderem Zieladressen und Datenmengen sehen. Ein VPN macht dich nicht anonym. Verwende auch im VPN HTTPS.

## Was kostet mich das?

FAV ist kostenlos. Wenn du einen Server mietest, zahlst du den Tarif deines Anbieters. Prüfe vorab, ob eine öffentliche IP-Adresse und genügend Datenvolumen im Preis enthalten sind.

## Speichert FAV mein Passwort?

FAV fragt das SSH- oder sudo-Passwort bei Bedarf ab und speichert es nicht dauerhaft. Bei der Einrichtung erstellt FAV einen eigenen SSH-Schlüssel, auch wenn du die SSH-Härtung ausgeschaltet lässt. Der private Schlüssel liegt im geschützten Speicher deines Geräts.

## Wie ziehe ich mit FAV auf ein neues Gerät um?

Erstelle unter **Einstellungen → Backup und Wiederherstellung** ein verschlüsseltes Backup. Übertrage die Datei `.favbackup` auf das neue Gerät und stelle sie dort in einer leeren FAV-Installation wieder her. Du brauchst das Backup-Passwort.

Der Server bleibt, wo er ist. Verwalte ihn danach nur vom neuen Gerät aus. Zwischen den beiden Installationen gibt es keinen Datenabgleich.

## Wie schalte ich das VPN ein?

Öffne in FAV das Profil deines Geräts. Importiere die Datei `.conf` in die WireGuard-App und aktiviere dort den Tunnel. Auf einem zweiten Gerät kannst du mit WireGuard auch den QR-Code aus FAV scannen. FAV selbst baut den VPN-Tunnel nicht auf.

## Was ändert die SSH-Härtung?

Unter **Erweiterte Optionen** kannst du die SSH-Härtung einschalten. Sie ist anfangs ausgeschaltet. FAV prüft die Anmeldung per Schlüssel, deaktiviert die SSH-Anmeldung als root und per Passwort und richtet fail2ban gegen wiederholte Fehlversuche ein.

Die Änderung betrifft den ganzen Server. Hinterlege vorher deinen eigenen öffentlichen SSH-Schlüssel und halte die Konsole deines Anbieters bereit. Falls ein Schritt fehlschlägt, prüfe, welche Anmeldemethoden noch funktionieren.

## Wie entferne ich einen Server?

Wähle im Servermenü **Server entfernen**. Prüfe zuerst, ob du dich auch ohne FAV anmelden kannst.

- **FAV trennen und entfernen** löscht den SSH-Schlüssel von FAV auf dem Server. Das VPN läuft weiter.
- **VPN und Dienste vom Server entfernen** baut zusätzlich die von FAV eingerichteten Dienste ab. Pakete und Benutzerkonto bleiben erhalten. Falls angeboten, kannst du auch die SSH-Härtung rückgängig machen.
- **Ohne Serverkontakt vergessen** löscht nur den lokalen Eintrag. Auch der SSH-Schlüssel von FAV bleibt auf dem Server.

In keinem Fall kündigt FAV deinen Mietvertrag.

## Wie melde ich ein Problem?

Suche in **Hilfe** nach dem Fehlercode. Falls du dort keine Lösung findest, öffne **Problem melden**. Prüfe den Entwurf und alle optionalen Diagnosedaten, bevor du den Bericht auf GitHub veröffentlichst. Entferne persönliche Angaben. Teile niemals Passwörter, Schlüssel, QR-Codes oder Profildateien.

## Was passiert mit IPv6?

Neue Profile leiten IPv4 und IPv6 durch den Tunnel. Für IPv6 prüft FAV, ob der Anbieter dem Server ein `/64`-Netz zugewiesen hat und ob der Rückweg funktioniert. Andernfalls weist der Server den IPv6-Verkehr aus dem Tunnel ab. Eine öffentliche IPv6-Adresse allein reicht nicht aus.

FAV prüft die Serverkonfiguration und das erzeugte Profil. Prüfe auf dem Zielgerät selbst, ob der Verkehr durch den Tunnel läuft und was bei einem Verbindungsabbruch passiert.

## Brauche ich für jedes Gerät ein eigenes Profil?

Ja. Wähle für jedes weitere Gerät **Peer hinzufügen**. So kannst du den Zugang einzeln widerrufen. QR-Code und `.conf`-Datei enthalten den privaten Schlüssel. Zeige oder übertrage sie nur auf dem vorgesehenen Gerät.

## Der Tunnel ist aktiv. Warum komme ich nicht ins Internet?

Prüfe in WireGuard, ob es kürzlich einen Handshake gab. Fehlt er, kontrolliere die Serveradresse, den UDP-Port und die Firewalls beim Anbieter und auf dem Server.

Gab es einen Handshake, prüfe den Internetzugang des Servers und die Weiterleitungsregeln. Funktionieren nur Domainnamen nicht, prüfe die DNS-Server im Profil.

## Was mache ich, wenn ich mein Telefon verliere?

Widerrufe den Peer des verlorenen Geräts. War dort auch FAV eingerichtet, entziehe dem Gerät zusätzlich den SSH-Zugang zum Server.

Beim Wiederherstellen eines Backups kannst du die SSH-Schlüssel von FAV ersetzen. Die separate Option **Alle Peers widerrufen** sperrt nach zwei Bestätigungen auf den erreichbaren Servern auch alle anderen Geräte, selbst wenn sie erst nach dem Backup hinzugekommen sind. Prüfe anschließend die ausstehenden Server.

## Welche Pakete aktualisiert FAV?

Unter **Updates verwalten** beschränkt **Nur FAV-Pakete** den Plan auf bereits installierte Pakete, die FAV nutzt. Auch andere Dienste können davon abhängen. **Gesamtes System** berücksichtigt weitere installierte Pakete, die APT aktualisieren kann.

Prüfe die Liste vor der Bestätigung. Updates können Dienste unterbrechen. Falls ein Neustart nötig ist, musst du ihn selbst ausführen.
