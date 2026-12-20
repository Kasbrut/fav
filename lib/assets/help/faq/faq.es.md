# Preguntas frecuentes

## ¿Para qué sirve una VPN?

WireGuard cifra el tráfico entre tu dispositivo y el servidor de la VPN. Cuando navegas a través del túnel, los sitios suelen ver la dirección IP del servidor. Sigue usando HTTPS para proteger la conexión hasta el sitio web.

## ¿Por qué necesito mi propio servidor?

FAV instala WireGuard en un servidor que tú administras. Tú eliges dónde alojarlo y quién puede conectarse. FAV no incluye alojamiento. El proveedor y los administradores pueden ver las IP de destino, los horarios y el volumen de tráfico. Tener tu propia VPN no garantiza el anonimato.

## ¿Cuánto cuesta mantener la VPN?

FAV es gratis. Si alquilas un servidor, comprueba el precio del alojamiento, cuánto tráfico incluye y qué pagarías si superas el límite. Algunos proveedores cobran aparte la IP pública.

## ¿FAV guarda mis contraseñas y claves?

FAV solo usa las contraseñas de SSH y sudo durante la operación. Guarda su clave SSH privada y los perfiles de WireGuard en el almacenamiento seguro del dispositivo. La copia de seguridad cifrada puede contener esas claves y perfiles. Protege el archivo y guarda la contraseña por separado.

## ¿Cómo cambio de dispositivo sin reinstalar la VPN?

En **Ajustes → Copia de seguridad y restauración**, crea un archivo `.favbackup` cifrado. Transfiérelo de forma segura y restáuralo en una instalación de FAV sin datos. Comprueba el acceso a cada servidor. A partir de entonces, adminístralos desde un único dispositivo, ya que los datos locales no se sincronizan.

## ¿Dónde activo la VPN?

FAV prepara el perfil. Para conectarte, abre el perfil del peer en FAV y sigue las instrucciones de importación. En la aplicación WireGuard, importa el archivo `.conf` o escanea el código QR desde otro dispositivo y activa el túnel.

## ¿Qué cambia al activar el refuerzo de SSH?

Esta opción desactiva el acceso SSH con contraseña y el acceso SSH como root en todo el servidor. También limita los intentos fallidos repetidos. FAV prueba el acceso con clave antes del cambio. Asegúrate de que los demás administradores también tengan una clave y conserva el acceso a la consola de recuperación.

## ¿Qué pasa si elimino un servidor?

En el menú del servidor, elige **Eliminar servidor**. Para retirar la VPN, marca **Eliminar VPN y servicios del servidor**. Comprueba antes cómo volverás a conectarte por SSH. Si está disponible, también puedes deshacer el refuerzo de SSH.

**Desconectar FAV y eliminar** retira la clave SSH de FAV y mantiene activa la VPN. **Olvidar sin contactar con el servidor** solo borra los datos locales. La clave sigue autorizada en el servidor. Ninguna de estas opciones cancela el alojamiento.

## ¿Cómo informo de un error?

Busca el código en **Ayuda**. Si el problema continúa, elige **Informar de un problema**. Revisa el borrador antes de abrir GitHub. Los informes son públicos. Quita los datos personales y nunca adjuntes claves, perfiles ni copias de seguridad. Para una vulnerabilidad, usa el canal privado del proyecto.

## ¿Qué ocurre con el tráfico IPv6?

Los perfiles v2 envían por defecto el tráfico IPv4 e IPv6 al túnel. Para dar salida a IPv6, FAV debe verificar que el proveedor haya delegado un prefijo `/64` y que el tráfico de vuelta llegue al servidor. En caso contrario, el servidor rechaza el tráfico IPv6 del túnel. Tener una IP pública IPv6 no basta.

FAV no verifica las rutas del dispositivo. Para evitar conexiones fuera de la VPN si se interrumpe el túnel, configura y prueba el bloqueo en el dispositivo.

## ¿Puedo usar un perfil en dos dispositivos?

Crea un peer por dispositivo. Si dos dispositivos comparten una clave, la conexión de uno puede interrumpir la del otro. El código QR y el archivo `.conf` contienen una clave privada. Si alguien obtiene una copia, revoca el peer y crea otro.

## El túnel está activo, ¿por qué no tengo internet?

En WireGuard, comprueba la hora del último intercambio de claves tras intentar abrir una web. Si no hay un intercambio reciente, revisa la dirección, el puerto UDP y los cortafuegos del proveedor y del servidor. Si lo hay, comprueba el DNS del perfil y la conexión del servidor a internet.

## He perdido el teléfono. ¿Cómo retiro sus accesos?

Revoca el peer del teléfono. Si tenía FAV instalado, retira también su clave SSH y conserva otra vía de acceso. Al restaurar una copia puedes sustituir las claves SSH y, tras dos confirmaciones, revocar **todos** los peers de los servidores accesibles, incluso los añadidos después de la copia. Revisa por separado cada servidor que no estuviera disponible.

## ¿Qué paquetes puede actualizar FAV?

Puedes limitar las actualizaciones a los paquetes que usa FAV o ampliarlas a todo el sistema. Otros servicios pueden depender de esos mismos paquetes. Revisa el plan de APT antes de confirmar. Algunos paquetes pueden quedar pendientes. Si hace falta reiniciar el servidor, tendrás que hacerlo tú.
