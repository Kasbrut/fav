# Firewall e abertura de portas

## Onde verifico as regras?

Tanto o provedor quanto o servidor podem filtrar conexões. Se os dois firewalls estiverem ativos, ambos precisam permitir o tráfego. O FAV configura o encaminhamento de pacotes e a tradução de endereços (NAT) da VPN. Ele não abre a porta do WireGuard no UFW nem no painel do provedor.

## Quais portas de entrada devo liberar?

Para administrar o servidor, permita **SSH por TCP** na porta configurada (por padrão, 22) a partir dos IPs usados na administração. Mantenha acesso ao console de recuperação antes de alterar essas regras.

Para a VPN, permita **WireGuard por UDP** na porta escolhida no FAV (por padrão, 51820). Se possível, limite a origem às redes dos seus dispositivos. O IP do celular pode mudar ao passar do Wi-Fi para a rede móvel. Confira também se as regras se aplicam a IPv4 ou IPv6.

Salve as regras sem substituir as demais. Confira se elas se aplicam ao servidor correto e refaça o teste da porta UDP nos detalhes do servidor no FAV.

## Documentação dos provedores

| Provedor | Documentação |
|----------|---------------|
| IONOS | https://www.ionos.com/help/server-cloud-infrastructure/firewall-policies/editing-a-firewall-policy/ |
| Hetzner Cloud | https://docs.hetzner.com/cloud/firewalls/overview |
| OVHcloud | https://help.ovhcloud.com (busque "VPS firewall") |
| Aruba Cloud | https://kb.arubacloud.com (busque "firewall") |
| DigitalOcean | https://docs.digitalocean.com/products/networking/firewalls/ |
| AWS Lightsail | https://docs.aws.amazon.com/lightsail/latest/userguide/amazon-lightsail-editing-firewall-rules.html |
| Google Cloud | https://cloud.google.com/firewall/docs/firewalls |
| Oracle Cloud | https://docs.oracle.com/iaas/Content/Network/Concepts/securityrules.htm |
