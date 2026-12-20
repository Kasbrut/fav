# Questions fréquentes

## À quoi sert un VPN ?

WireGuard chiffre les échanges entre votre appareil et le serveur VPN. Pour le trafic qui passe par ce tunnel, les sites voient généralement l’adresse IP du serveur. Continuez à utiliser HTTPS pour protéger les échanges jusqu’au site.

## Pourquoi dois-je fournir un serveur ?

FAV installe WireGuard sur un serveur que vous administrez. Vous choisissez où il se trouve et qui peut s’y connecter. FAV ne fournit pas de serveur. L’hébergeur et les administrateurs peuvent observer les adresses IP de destination, les horaires et le volume des échanges. Le VPN ne garantit donc pas l’anonymat.

## Combien coûte le VPN ?

FAV est gratuit. Si vous louez un serveur, vérifiez le tarif de l’hébergement, le trafic inclus et le prix des dépassements. Une adresse IP publique peut aussi être facturée séparément.

## FAV conserve-t-il mes mots de passe et mes clés ?

FAV utilise les mots de passe SSH et sudo le temps de l’opération. Il conserve sa clé SSH privée et les profils WireGuard dans le stockage sécurisé de l’appareil. La sauvegarde chiffrée peut contenir ces clés et profils. Protégez le fichier et gardez son mot de passe à part.

## Comment changer d’appareil sans réinstaller le VPN ?

Dans **Paramètres → Sauvegarde et restauration**, créez un fichier `.favbackup` chiffré. Transférez-le de façon sûre, puis restaurez-le dans une nouvelle installation de FAV sans données. Vérifiez l’accès à chaque serveur. Gérez-les ensuite depuis un seul appareil, car les données locales ne se synchronisent pas.

## Où activer le VPN ?

FAV prépare le profil. Pour vous connecter, ouvrez le profil du pair dans FAV et suivez les instructions d’importation. Dans l’application WireGuard, importez le fichier `.conf` ou scannez le code QR depuis un autre appareil, puis activez le tunnel.

## Que change le renforcement SSH ?

Cette option désactive les connexions SSH par mot de passe et celles du compte root sur tout le serveur. Elle ajoute une protection contre les tentatives répétées. FAV teste l’accès par clé avant la modification. Vérifiez que les autres administrateurs ont aussi une clé et gardez la console de secours à portée de main.

## Que se passe-t-il si je supprime un serveur ?

Dans le menu du serveur, choisissez **Supprimer le serveur**. Pour arrêter le VPN, cochez **Supprimer le VPN et les services du serveur**. Vérifiez d’abord comment vous vous reconnecterez en SSH. Si l’option est disponible, vous pouvez aussi annuler le renforcement SSH.

**Déconnecter FAV et supprimer** retire la clé SSH de FAV et laisse le VPN actif. **Oublier sans contacter le serveur** efface seulement les données locales. La clé reste alors autorisée sur le serveur. Aucune de ces actions ne résilie votre contrat d’hébergement.

## Comment signaler une erreur ?

Recherchez le code dans **Aide**. Si le problème persiste, choisissez **Signaler un problème**. Relisez le brouillon avant d’ouvrir GitHub. Les signalements sont publics. Retirez les données personnelles et ne joignez jamais de clé, de profil ni de sauvegarde. Pour une faille de sécurité, utilisez le canal privé du projet.

## Que devient le trafic IPv6 ?

Les profils v2 dirigent par défaut IPv4 et IPv6 vers le tunnel. Pour acheminer IPv6 vers Internet, FAV doit vérifier que l’hébergeur a délégué un préfixe `/64` et que le trafic de retour arrive au serveur. Sinon, le serveur rejette le trafic IPv6 du tunnel. Une adresse IPv6 publique ne suffit pas.

FAV ne vérifie pas les routes de l’appareil. Pour éviter les connexions hors VPN quand le tunnel s’arrête, configurez et testez le blocage sur l’appareil.

## Puis-je utiliser un même profil sur deux appareils ?

Créez un pair par appareil. Si deux appareils partagent une clé, la connexion de l’un peut interrompre celle de l’autre. Le code QR et le fichier `.conf` contiennent une clé privée. Si quelqu’un en obtient une copie, révoquez le pair et créez-en un autre.

## Le tunnel est actif, pourquoi Internet ne fonctionne-t-il pas ?

Dans WireGuard, vérifiez la date du dernier échange de clés après avoir tenté d’ouvrir un site. Si aucun échange récent n’apparaît, vérifiez l’adresse, le port UDP et les deux pare-feu, chez l’hébergeur et sur le serveur. Sinon, vérifiez le DNS du profil et l’accès du serveur à Internet.

## J’ai perdu mon téléphone. Comment retirer ses accès ?

Révoquez le pair du téléphone. Si FAV y était installé, retirez aussi sa clé SSH en conservant un autre accès. La restauration d’une sauvegarde permet de remplacer les clés SSH et, après deux confirmations, de révoquer **tous** les pairs des serveurs accessibles, même ceux ajoutés après la sauvegarde. Vérifiez séparément chaque serveur resté hors ligne.

## Quels paquets FAV peut-il mettre à jour ?

Vous pouvez limiter les mises à jour aux paquets utilisés par FAV ou les étendre au système entier. D’autres services peuvent dépendre des mêmes paquets. Vérifiez le plan APT avant de confirmer. Certains paquets peuvent rester en attente. Si un redémarrage du serveur est nécessaire, c’est à vous de le lancer.
