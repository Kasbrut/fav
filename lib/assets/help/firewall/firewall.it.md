# Firewall e apertura porte

## Dove devo consentire il traffico?

Il provider può filtrare le connessioni prima che arrivino al server. Anche il server può avere un firewall, per esempio UFW. Controlla entrambi. FAV configura l’inoltro e il NAT per la VPN. Spetta a te autorizzare il traffico in ingresso nei firewall.

## Quale regola devo aggiungere?

Nel pannello del provider cerca le regole di rete, a volte chiamate *security group*. Seleziona il server giusto e consenti il traffico **UDP in ingresso** sulla **porta 51820** o su quella che hai scelto in FAV. Se il firewall del server è attivo, verifica la stessa regola anche lì.

Limita le sorgenti alle reti da cui userai la VPN, se le conosci. Se passi spesso dal Wi-Fi alla rete mobile, il tuo indirizzo può cambiare. Verifica che la regola copra anche la nuova rete e, se ti colleghi a un indirizzo IPv6, le sorgenti IPv6.

Mantieni l’accesso SSH dalla tua rete sulla porta TCP configurata. Non disattivare il firewall per provare la VPN.

## Istruzioni del provider

- [IONOS](https://www.ionos.com/help/server-cloud-infrastructure/firewall-policies/editing-a-firewall-policy/)
- [Hetzner Cloud](https://docs.hetzner.com/cloud/firewalls/overview)
- [OVHcloud](https://help.ovhcloud.com)
- [Aruba Cloud](https://kb.arubacloud.com)
- [DigitalOcean](https://docs.digitalocean.com/products/networking/firewalls/)
- [AWS Lightsail](https://docs.aws.amazon.com/lightsail/latest/userguide/amazon-lightsail-editing-firewall-rules.html)
- [Google Cloud](https://cloud.google.com/firewall/docs/firewalls)
- [Oracle Cloud](https://docs.oracle.com/iaas/Content/Network/Concepts/securityrules.htm)
