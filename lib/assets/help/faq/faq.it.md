# Domande frequenti

## A cosa serve una VPN?

Quando attivi WireGuard, il traffico che passa nella VPN viaggia in un tunnel cifrato dal dispositivo al server. Per esempio, se navighi attraverso il tunnel da una rete Wi-Fi pubblica, i siti vedono l’indirizzo IP del server.

## Perché mi serve un server? Chi può vedere il mio traffico?

FAV configura la VPN su un server che amministri tu. Se ne hai già uno dedicato e compatibile, puoi usare quello. FAV non fornisce server né un abbonamento VPN.

Chi gestisce il server o la rete del provider può vedere a quali indirizzi IP si collega il server. HTTPS protegge il contenuto delle pagine anche nel tratto tra server e sito. I siti possono comunque riconoscerti, per esempio quando accedi al tuo account.

## Quanto costa usare FAV?

FAV è gratuito. Se affitti un server, controlla il canone, il costo dell’indirizzo IP e quanto traffico è incluso. Alcuni provider addebitano un extra se superi la soglia.

## FAV salva la password del server?

FAV chiede le password di accesso e di `sudo` quando servono e non le salva. Durante l’installazione crea una chiave SSH anche se lasci disattivato l’hardening. Conserva la chiave privata nell’archivio sicuro del dispositivo per gli accessi successivi.

## Come trasferisco FAV su un altro telefono?

Sul vecchio telefono apri **Impostazioni → Backup e ripristino**, crea un backup cifrato e trasferisci il file `.favbackup` in modo sicuro. Conserva la password separatamente. FAV non può recuperarla.

Sul nuovo telefono ripristina il file in un’installazione vuota di FAV e completa le verifiche dei server. Da quel momento gestiscili da un solo dispositivo. Le modifiche locali non si sincronizzano. Se vuoi usare la VPN anche sul nuovo telefono, importa un profilo in WireGuard.

## Ho installato WireGuard sul server. Come attivo la VPN?

Apri il server in FAV e scegli il tuo peer. Sullo stesso dispositivo salva il profilo `.conf` e importalo nell’app WireGuard. Su un altro telefono puoi invece aprire WireGuard e scansionare il codice QR mostrato da FAV.

Attiva il tunnel in WireGuard. Puoi chiudere FAV senza interrompere la VPN.

## Cosa cambia se attivo l’hardening SSH?

Questa opzione riguarda l’intero server. FAV verifica l’accesso con chiave prima di disabilitare le password SSH e l’accesso diretto come `root`. Configura anche fail2ban per limitare i tentativi di accesso ripetuti.

Prima di attivarla, assicurati che chi deve accedere abbia una chiave funzionante. Tieni a portata di mano la console di recupero del provider nel caso in cui non riuscissi più a collegarti.

## Come rimuovo un server senza spegnere la VPN?

Apri il menu del server e scegli **Rimuovi server**. Le opzioni hanno effetti diversi.

- **Disconnetti FAV e rimuovi** elimina la chiave SSH di FAV dal server e rimuove i dati locali. La VPN resta attiva.
- **Rimuovi VPN e servizi dal server** interrompe la VPN anche per gli altri dispositivi. Se disponibile, puoi anche annullare l’hardening SSH.
- **Dimentica senza contattare il server** cancella solo i dati locali. La VPN e la chiave SSH di FAV restano sul server.

Prima di rimuovere la chiave di FAV, verifica di avere un altro modo per accedere al server.

## Come posso risolvere un errore o segnalarlo?

Cerca il codice in **Aiuto**, per esempio [ERR-AUTH-02](help-error://ERR-AUTH-02) se mancano i permessi di amministratore. In **Impostazioni → Registro eventi** puoi controllare cosa è successo.

Se il problema continua, scegli **Segnala un problema** e rileggi l’anteprima. Le segnalazioni su GitHub sono pubbliche. Togli i dati personali e non allegare password, chiavi private, codici QR, profili o backup. Controlla anche gli eventuali log.

## Cosa succede al traffico IPv6? E se il tunnel si interrompe?

I nuovi profili includono le rotte predefinite IPv4 e IPv6. FAV usa IPv6 per l’accesso a Internet solo se verifica il percorso di ritorno per un prefisso `/64` delegato dal provider. Altrimenti il profilo invia comunque IPv6 nel tunnel e il server lo blocca. Il solo indirizzo IPv6 pubblico del server non basta.

A tunnel spento il dispositivo potrebbe tornare a usare la rete normale. Su Android verifica se puoi attivare **VPN sempre attiva** e **Blocca connessioni senza VPN** per WireGuard. Prova il comportamento sul dispositivo. FAV non può verificarlo.

## Posso usare lo stesso profilo su più dispositivi?

Crea un peer per ogni dispositivo con **Aggiungi peer**. Se due dispositivi usano la stessa chiave, la connessione può passare dall’uno all’altro. Con profili separati puoi revocare l’accesso a un solo dispositivo.

Il codice QR e il file `.conf` contengono la chiave privata del peer. Mostrali o trasferiscili solo al dispositivo a cui sono destinati.

## WireGuard è attivo ma non riesco a navigare. Cosa controllo?

Prova prima la connessione a Internet senza VPN, se puoi farlo in sicurezza. Poi riattiva il tunnel e cerca l’ultimo [handshake](glossary://handshake) in WireGuard mentre provi ad aprire una pagina.

- Se non c’è uno scambio recente, controlla l’indirizzo del server e la porta UDP nel profilo e nei firewall. FAV usa 51820 se non l’hai cambiata.
- Se lo scambio è recente, verifica che il server abbia accesso a Internet. Se gli indirizzi IP funzionano ma i nomi dei siti no, controlla il DNS del profilo.

## Ho perso il telefono. Come blocco l’accesso?

Se sul telefono usavi solo WireGuard, revoca il suo peer. Se c’era anche FAV, proteggi subito l’accesso al server. Da una console fidata puoi rimuovere la chiave SSH del dispositivo smarrito.

Se hai un backup, durante il ripristino puoi sostituire le chiavi SSH di FAV sui server raggiungibili. L’opzione **Revoca tutti i peer esistenti** disconnette anche gli altri dispositivi, inclusi quelli aggiunti dopo il backup. Dovrai creare nuovi profili. Verifica separatamente i server che non erano raggiungibili.

## Quali pacchetti aggiorna FAV?

In **Gestisci aggiornamenti**, scegli **Solo pacchetti FAV** per limitare il piano ai pacchetti usati da FAV. Anche altri servizi potrebbero utilizzarli. **Intero sistema** estende il controllo agli altri pacchetti aggiornabili tramite APT.

Controlla pacchetti e versioni prima di confermare. Alcuni servizi potrebbero interrompersi. Se serve riavviare il server, dovrai farlo tu.
