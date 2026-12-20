# Pare-feu et ouverture de ports

## Où vérifier les règles ?

Votre hébergeur et le serveur peuvent chacun filtrer les connexions. Si les deux pare-feu sont actifs, le trafic doit être autorisé sur les deux. FAV configure le transfert des paquets et la traduction d’adresses (NAT) pour le VPN. Il n’ouvre pas le port WireGuard dans UFW ni dans le panneau de l’hébergeur.

## Quels ports autoriser en entrée ?

Pour administrer le serveur, autorisez **SSH en TCP** sur le port configuré (22 par défaut) depuis vos adresses d’administration. Conservez un accès à la console de secours avant de modifier ces règles.

Pour le VPN, autorisez **WireGuard en UDP** sur le port choisi dans FAV (51820 par défaut). Limitez les sources aux réseaux de vos appareils si possible. Un téléphone qui passe du Wi-Fi au réseau mobile peut changer d’adresse. Vérifiez aussi si les règles s’appliquent en IPv4 ou en IPv6.

Enregistrez les règles sans remplacer les autres. Vérifiez qu’elles s’appliquent au bon serveur, puis relancez le test du port UDP depuis sa fiche dans FAV.

## Documentation des hébergeurs

| Fournisseur | Documentation |
|----------|---------------|
| IONOS | https://www.ionos.com/help/server-cloud-infrastructure/firewall-policies/editing-a-firewall-policy/ |
| Hetzner Cloud | https://docs.hetzner.com/cloud/firewalls/overview |
| OVHcloud | https://help.ovhcloud.com (rechercher « VPS firewall ») |
| Aruba Cloud | https://kb.arubacloud.com (rechercher « firewall ») |
| DigitalOcean | https://docs.digitalocean.com/products/networking/firewalls/ |
| AWS Lightsail | https://docs.aws.amazon.com/lightsail/latest/userguide/amazon-lightsail-editing-firewall-rules.html |
| Google Cloud | https://cloud.google.com/firewall/docs/firewalls |
| Oracle Cloud | https://docs.oracle.com/iaas/Content/Network/Concepts/securityrules.htm |
