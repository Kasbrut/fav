# Cortafuegos y apertura de puertos

## ¿Dónde reviso las reglas?

Tanto el proveedor como el servidor pueden filtrar las conexiones. Si ambos cortafuegos están activos, los dos deben permitir el tráfico. FAV configura el reenvío de paquetes y la traducción de direcciones (NAT) para la VPN. No abre el puerto de WireGuard en UFW ni en el panel del proveedor.

## ¿Qué puertos de entrada debo permitir?

Para administrar el servidor, permite **SSH por TCP** en el puerto configurado (22 por defecto) desde las IP de administración. Conserva el acceso a la consola de recuperación antes de modificar estas reglas.

Para la VPN, permite **WireGuard por UDP** en el puerto elegido en FAV (51820 por defecto). Limita el origen a las redes de tus dispositivos si es posible. La IP del teléfono puede cambiar al pasar de wifi a datos móviles. Comprueba también si las reglas se aplican a IPv4 o a IPv6.

Guarda las reglas sin sustituir las demás. Comprueba que se apliquen al servidor correcto y repite la prueba del puerto UDP desde los detalles del servidor en FAV.

## Documentación de los proveedores

| Proveedor | Documentación |
|----------|---------------|
| IONOS | https://www.ionos.com/help/server-cloud-infrastructure/firewall-policies/editing-a-firewall-policy/ |
| Hetzner Cloud | https://docs.hetzner.com/cloud/firewalls/overview |
| OVHcloud | https://help.ovhcloud.com (busca "VPS firewall") |
| Aruba Cloud | https://kb.arubacloud.com (busca "firewall") |
| DigitalOcean | https://docs.digitalocean.com/products/networking/firewalls/ |
| AWS Lightsail | https://docs.aws.amazon.com/lightsail/latest/userguide/amazon-lightsail-editing-firewall-rules.html |
| Google Cloud | https://cloud.google.com/firewall/docs/firewalls |
| Oracle Cloud | https://docs.oracle.com/iaas/Content/Network/Concepts/securityrules.htm |
