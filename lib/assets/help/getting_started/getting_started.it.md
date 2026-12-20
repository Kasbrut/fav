# Il tuo primo server

## 1. Scegli un server dedicato

Usa un server dedicato alla [VPN](glossary://vpn). Se non ne hai uno, puoi affittare una macchina virtuale (VPS). Scegli **Debian 12 o 13** oppure **Ubuntu 24.04 o 26.04**, con systemd, Bash, APT e kernel Linux 5.6 o successivo. Il server deve poter raggiungere Internet tramite IPv4 e scaricare i pacchetti.

Ti servono l’indirizzo pubblico, la porta [SSH](glossary://ssh) e un account con password. Puoi usare `root` o un utente con permessi [sudo](glossary://sudo). Verifica di poter aprire la console di recupero del provider prima di modificare il server.

## 2. Controlla le porte

Verifica le regole del [firewall](glossary://firewall) sia nel pannello del provider sia sul server. Consenti il traffico in ingresso sulla [porta UDP](glossary://udp-port) scelta per WireGuard. FAV propone **51820**.

Per amministrare il server devi anche poter raggiungere la porta SSH (di solito TCP 22) dalla tua rete. In **Aiuto → Firewall e apertura porte** trovi le istruzioni e i link dei provider.

## 3. Collega FAV al server

In **Server** scegli **Aggiungi un server**. Dai un nome al server e inserisci indirizzo, porta SSH, nome utente e password. Se accedi come `root`, scegli anche le credenziali del nuovo utente che FAV userà per gestire il server.

Controlla **Opzioni avanzate** se hai cambiato la porta WireGuard o vuoi configurare la rete, il monitoraggio o la protezione SSH. Tocca **Connetti e installa**.

Prima di confermare, confronta l’[impronta della chiave SSH](glossary://fingerprint) mostrata da FAV con quella ottenuta dalla console del provider per lo stesso tipo di chiave. Se non corrispondono o non puoi verificarla, fermati.

## 4. Controlla l’esito dell’installazione

FAV verifica il sistema e mostra l’avanzamento. Se perdi la connessione dopo l’avvio degli script, il lavoro può continuare sul server. Riapri FAV e controlla lo stato prima di riprovare. Potrebbe servirti ancora la password per `sudo`.

Se compare un avviso sulla porta UDP, controlla entrambi i firewall. Un’installazione riuscita non garantisce che i dispositivi riescano a raggiungere la VPN.

## 5. Attiva la VPN in WireGuard

Apri il primo [peer](glossary://peer) creato durante l’installazione. Se devi aggiungere un altro dispositivo, scegli **Aggiungi peer**.

- Sullo stesso dispositivo, salva il profilo `.conf` e importalo nell’app WireGuard.
- Su un altro telefono, scegli l’importazione da codice QR in WireGuard e inquadra il codice mostrato da FAV.

Il file e il codice contengono la chiave privata del peer. Tienili al sicuro. Attiva il tunnel in WireGuard e verifica che tu riesca a navigare.

## IPv6 e interruzioni della VPN

I nuovi profili instradano IPv4 e IPv6 nel tunnel. FAV usa IPv6 per l’accesso a Internet solo se verifica il percorso di ritorno per un prefisso `/64` delegato dal provider. Altrimenti assegna un indirizzo IPv6 locale (ULA) e il server blocca quel traffico.

Un [handshake](glossary://handshake) recente indica che i due peer hanno comunicato. Da solo non dimostra che tutto il traffico passi nella VPN. Controlla anche cosa succede se il tunnel si interrompe. Su Android verifica le opzioni **VPN sempre attiva** e **Blocca connessioni senza VPN**. Sugli altri sistemi controlla le impostazioni del client e del firewall.
