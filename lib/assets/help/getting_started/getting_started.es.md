# Tu primer servidor

Prepara el servidor, instala WireGuard y conecta tu primer dispositivo.

## 1. Elige un servidor

Dedica un servidor a tu [VPN](glossary://vpn), por ejemplo un servidor virtual privado (VPS). Usa Debian 12 o 13, o Ubuntu 24.04 o 26.04, con systemd, Bash, APT y acceso a los repositorios de paquetes. FAV modifica la red del servidor. Evita las máquinas que ya alojan otros servicios.

Comprueba la dirección pública y el puerto [SSH](glossary://ssh). Necesitas una cuenta root o con permisos sudo y una contraseña de SSH. Conserva el acceso a la consola de recuperación del proveedor.

## 2. Comprueba los puertos

Revisa el [cortafuegos](glossary://firewall) del proveedor y el del servidor. Permite conexiones SSH desde tu IP al puerto TCP elegido (22 por defecto) y tráfico de WireGuard desde los dispositivos al [puerto UDP](glossary://udp-port) elegido (51820 por defecto). Consulta **Cortafuegos y apertura de puertos** en Ayuda.

## 3. Añade el servidor a FAV

Elige **Añadir un servidor** e introduce los datos de conexión. Si cambiaste el puerto de WireGuard, indícalo en **Opciones avanzadas**. Pulsa **Conectar e instalar**.

Compara la [huella](glossary://fingerprint) de la clave SSH del servidor con la de esa misma clave en la consola del proveedor. Si no coincide o tienes dudas, cancela la conexión.

## 4. Sigue la instalación

FAV comprueba el servidor e inicia la instalación. Una vez en marcha, puede continuar en el servidor aunque cierres FAV. Vuelve a abrir la aplicación y comprueba el progreso antes de empezar de nuevo. Es posible que sudo vuelva a pedir la contraseña.

## 5. Conecta un dispositivo

Abre el primer perfil creado durante la instalación. En el mismo dispositivo, guarda el archivo `.conf` e impórtalo en WireGuard. En otro dispositivo también puedes escanear el código QR desde WireGuard si ofrece esa opción. El archivo y el código contienen una clave privada. No los publiques.

Activa el túnel en WireGuard y prueba la conexión. Para cada dispositivo adicional, elige **Añadir peer** en los detalles del servidor e importa su propio perfil.

## IPv6 y protección de la conexión

Los perfiles v2 dirigen IPv4 e IPv6 al túnel. Si FAV no puede comprobar la delegación de un prefijo `/64` y la ruta de retorno, usa direcciones IPv6 locales (ULA) y el servidor rechaza el tráfico IPv6 del túnel.

Incluso tras un intercambio de claves, FAV no puede comprobar las rutas del dispositivo ni bloquear conexiones fuera de la VPN. Si necesitas ese bloqueo, configúralo y pruébalo en cada dispositivo. En Android busca las opciones de VPN siempre activa y bloqueo de conexiones sin VPN para WireGuard.
