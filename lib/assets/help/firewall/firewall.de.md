# Firewall und Portfreigabe

## Welche Regeln brauche ich?

WireGuard muss auf dem gewählten UDP-Port erreichbar sein. Prüfe die Firewall beim Anbieter und die auf dem Server. FAV richtet die Weiterleitung und NAT ein. Eine zusätzliche Firewall wie UFW kann eingehenden Verkehr trotzdem blockieren.

## WireGuard freigeben

Öffne im Anbieterportal die Firewall oder die Sicherheitsgruppe, die deinem Server zugeordnet ist. Erlaube eingehenden **UDP**-Verkehr auf Port **51820** oder dem Port, den du in FAV gewählt hast.

Beschränke die Quelle nach Möglichkeit auf die Netze deiner Geräte. Wenn du oft das Netz wechselst, kannst du für diesen UDP-Port alle IPv4-Adressen (`0.0.0.0/0`) zulassen. Für einen per IPv6 erreichbaren Server gilt eine separate IPv6-Regel.

Speichere die Regel. Ändere keine anderen Freigaben und lass deinen SSH-Zugang offen. Prüfe den UDP-Port anschließend in den Serverdetails.

## Anleitungen der Anbieter

- [IONOS](https://www.ionos.com/help/server-cloud-infrastructure/firewall-policies/editing-a-firewall-policy/)
- [Hetzner Cloud](https://docs.hetzner.com/cloud/firewalls/overview)
- [OVHcloud](https://help.ovhcloud.com)
- [Aruba Cloud](https://kb.arubacloud.com)
- [DigitalOcean](https://docs.digitalocean.com/products/networking/firewalls/)
- [AWS Lightsail](https://docs.aws.amazon.com/lightsail/latest/userguide/amazon-lightsail-editing-firewall-rules.html)
- [Google Cloud](https://cloud.google.com/firewall/docs/firewalls)
- [Oracle Cloud](https://docs.oracle.com/iaas/Content/Network/Concepts/securityrules.htm)
