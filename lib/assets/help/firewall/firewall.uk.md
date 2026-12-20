# Брандмауер і відкриття портів

## Які правила перевірити

Брандмауер провайдера й брандмауер самого сервера можуть працювати одночасно. Навіть якщо FAV успішно встановив WireGuard через SSH, вхідні пакети WireGuard усе ще можуть блокуватися.

## Як дозволити підключення

У панелі провайдера знайдіть правила для вашого сервера. Вони можуть називатися *Firewall* або *Security groups*. Перевірте правило для вхідного трафіку через **UDP**. Укажіть порт WireGuard із налаштувань сервера (за замовчуванням **51820**). Дозволу для TCP недостатньо.

За можливості обмежте джерела адресами ваших пристроїв. Коли телефон змінює мережу, його публічна адреса може змінитися. Переконайтеся, що правило діє для потрібного сервера й версії IP.

FAV налаштовує пересилання пакетів і NAT для VPN. Якщо на сервері працює UFW або інший брандмауер, окремо дозвольте в ньому вхідний трафік на той самий UDP-порт. Збережіть правила доступу через SSH. Потім повторіть перевірку порту у FAV.

## Документація провайдерів

- [IONOS](https://www.ionos.com/help/server-cloud-infrastructure/firewall-policies/editing-a-firewall-policy/)
- [Hetzner Cloud](https://docs.hetzner.com/cloud/firewalls/overview)
- [OVHcloud](https://help.ovhcloud.com)
- [Aruba Cloud](https://kb.arubacloud.com)
- [DigitalOcean](https://docs.digitalocean.com/products/networking/firewalls/)
- [AWS Lightsail](https://docs.aws.amazon.com/lightsail/latest/userguide/amazon-lightsail-editing-firewall-rules.html)
- [Google Cloud](https://cloud.google.com/firewall/docs/firewalls)
- [Oracle Cloud](https://docs.oracle.com/iaas/Content/Network/Concepts/securityrules.htm)
