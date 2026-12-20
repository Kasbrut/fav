# Votre premier serveur

Préparez le serveur, installez WireGuard et connectez un premier appareil.

## 1. Choisir un serveur

Réservez un serveur à votre [VPN](glossary://vpn), par exemple un serveur virtuel privé (VPS). Utilisez Debian 12 ou 13, ou Ubuntu 24.04 ou 26.04, avec systemd, Bash, APT et un accès aux dépôts de paquets. FAV modifie le réseau du serveur. Évitez les machines qui hébergent déjà d’autres services.

Vérifiez l’adresse publique et le port [SSH](glossary://ssh). Il vous faut un compte root ou un compte avec les droits sudo et un mot de passe SSH. Gardez accès à la console de secours de votre hébergeur.

## 2. Vérifier les ports

Vérifiez le [pare-feu](glossary://firewall) de l’hébergeur et celui du serveur. Autorisez les connexions SSH depuis votre adresse sur le port TCP choisi (22 par défaut) et le trafic WireGuard des appareils sur le [port UDP](glossary://udp-port) choisi (51820 par défaut). Consultez **Pare-feu et ouverture de ports** dans l’aide.

## 3. Ajouter le serveur à FAV

Choisissez **Ajouter un serveur** et saisissez les données de connexion. Si vous avez choisi un autre port WireGuard, indiquez-le dans **Options avancées**. Appuyez sur **Se connecter et installer**.

Comparez l’[empreinte](glossary://fingerprint) de la clé SSH du serveur avec celle de la même clé dans la console de l’hébergeur. En cas de doute ou de différence, annulez la connexion.

## 4. Suivre l’installation

FAV vérifie le serveur et lance l’installation. Une fois lancé, le programme d’installation peut continuer sur le serveur si vous fermez FAV. Rouvrez l’application pour vérifier sa progression avant de recommencer. sudo peut redemander votre mot de passe.

## 5. Connecter un appareil

Ouvrez le premier profil créé pendant l’installation. Sur le même appareil, enregistrez le fichier `.conf` et importez-le dans WireGuard. Sur un autre appareil, vous pouvez aussi scanner le code QR depuis WireGuard si cette option est disponible. Le fichier et le code contiennent une clé privée. Gardez-les secrets.

Activez le tunnel dans WireGuard et testez la connexion. Pour chaque appareil supplémentaire, choisissez **Ajouter un pair** dans la fiche du serveur et importez son propre profil.

## IPv6 et protection de la connexion

Les profils v2 acheminent IPv4 et IPv6 vers le tunnel. Si FAV ne peut pas vérifier la délégation d’un préfixe `/64` et le chemin de retour, il utilise des adresses IPv6 locales (ULA) et le serveur rejette le trafic IPv6 du tunnel.

Même après un échange de clés, FAV ne peut pas vérifier les routes de l’appareil ni bloquer les connexions hors VPN. Si vous avez besoin de ce blocage, configurez-le et testez-le sur chaque appareil. Sur Android, recherchez les options de VPN permanent et de blocage des connexions sans VPN pour WireGuard.
