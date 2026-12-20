# Güvenlik duvarı ve bağlantı noktası açma

## Hangi kurallar gerekli?

WireGuard'ın seçtiğiniz UDP bağlantı noktasından gelen trafiği alabilmesi gerekir. Hem sağlayıcının hem sunucunun güvenlik duvarını kontrol edin. FAV yönlendirmeyi ve NAT kurallarını yapılandırır. UFW gibi ayrı bir güvenlik duvarı gelen trafiği yine de engelleyebilir.

## WireGuard trafiğine izin verin

Sağlayıcının panelinde sunucunuza bağlı güvenlik duvarını veya güvenlik grubunu açın. **51820** numaralı bağlantı noktasına veya FAV'da seçtiğiniz bağlantı noktasına gelen **UDP** trafiğine izin verin.

Mümkünse kaynağı cihazlarınızın kullandığı ağlarla sınırlayın. Sık sık ağ değiştiriyorsanız yalnızca bu UDP bağlantı noktası için tüm IPv4 adreslerine (`0.0.0.0/0`) izin verebilirsiniz. Sunucuya IPv6 üzerinden bağlanmak için ayrı bir IPv6 kuralı gerekir.

Kuralı kaydedin. Diğer kuralları değiştirmeyin ve SSH erişiminizi açık tutun. Ardından sunucu ayrıntılarında UDP bağlantı noktasını kontrol edin.

## Sağlayıcıların belgeleri

- [IONOS](https://www.ionos.com/help/server-cloud-infrastructure/firewall-policies/editing-a-firewall-policy/)
- [Hetzner Cloud](https://docs.hetzner.com/cloud/firewalls/overview)
- [OVHcloud](https://help.ovhcloud.com)
- [Aruba Cloud](https://kb.arubacloud.com)
- [DigitalOcean](https://docs.digitalocean.com/products/networking/firewalls/)
- [AWS Lightsail](https://docs.aws.amazon.com/lightsail/latest/userguide/amazon-lightsail-editing-firewall-rules.html)
- [Google Cloud](https://cloud.google.com/firewall/docs/firewalls)
- [Oracle Cloud](https://docs.oracle.com/iaas/Content/Network/Concepts/securityrules.htm)
