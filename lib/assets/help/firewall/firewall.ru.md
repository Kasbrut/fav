# Брандмауэр и открытие портов

## Какие правила проверить

Брандмауэр провайдера и брандмауэр самого сервера могут работать одновременно. Даже если FAV успешно установил WireGuard через SSH, входящие пакеты WireGuard всё ещё могут блокироваться.

## Как разрешить подключения

В панели провайдера найдите правила для вашего сервера. Они могут называться *Firewall* или *Security groups*. Проверьте правило для входящего трафика по **UDP**. Укажите порт WireGuard из настроек сервера (по умолчанию **51820**). Разрешения для TCP недостаточно.

По возможности ограничьте источники адресами ваших устройств. Если телефон меняет сети, учтите, что его публичный адрес может измениться. Проверьте, что правило применяется к нужному серверу и версии IP.

FAV настраивает пересылку пакетов и NAT для VPN. Если на сервере работает UFW или другой брандмауэр, отдельно разрешите в нём входящий трафик на тот же UDP-порт. Сохраните правила доступа по SSH. Затем повторите проверку порта в FAV.

## Документация провайдеров

- [IONOS](https://www.ionos.com/help/server-cloud-infrastructure/firewall-policies/editing-a-firewall-policy/)
- [Hetzner Cloud](https://docs.hetzner.com/cloud/firewalls/overview)
- [OVHcloud](https://help.ovhcloud.com)
- [Aruba Cloud](https://kb.arubacloud.com)
- [DigitalOcean](https://docs.digitalocean.com/products/networking/firewalls/)
- [AWS Lightsail](https://docs.aws.amazon.com/lightsail/latest/userguide/amazon-lightsail-editing-firewall-rules.html)
- [Google Cloud](https://cloud.google.com/firewall/docs/firewalls)
- [Oracle Cloud](https://docs.oracle.com/iaas/Content/Network/Concepts/securityrules.htm)
