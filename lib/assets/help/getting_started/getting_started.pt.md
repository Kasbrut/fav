# Seu primeiro servidor

Prepare o servidor, instale o WireGuard e conecte o primeiro dispositivo.

## 1. Escolha um servidor

Reserve um servidor para a [VPN](glossary://vpn), como um servidor virtual privado (VPS). Use Debian 12 ou 13 ou Ubuntu 24.04 ou 26.04, com systemd, Bash, APT e acesso aos repositórios de pacotes. O FAV altera a rede do servidor. Evite máquinas que já hospedam outros serviços.

Confira o endereço público e a porta [SSH](glossary://ssh). Você precisa de uma conta root ou com permissão para usar sudo e de uma senha SSH. Mantenha acesso ao console de recuperação do provedor.

## 2. Confira as portas

Confira o [firewall](glossary://firewall) do provedor e o do servidor. Permita conexões SSH do seu IP na porta TCP escolhida (por padrão, 22) e tráfego do WireGuard dos dispositivos na [porta UDP](glossary://udp-port) escolhida (por padrão, 51820). Consulte **Firewall e abertura de portas** na Ajuda.

## 3. Adicione o servidor ao FAV

Escolha **Adicionar servidor** e informe os dados de conexão. Se mudou a porta do WireGuard, informe a nova porta em **Opções avançadas**. Toque em **Conectar e instalar**.

Compare a [impressão digital](glossary://fingerprint) da chave SSH do servidor com a da mesma chave no console do provedor. Se houver divergência ou dúvida, cancele a conexão.

## 4. Acompanhe a instalação

O FAV verifica o servidor e inicia a instalação. Depois de iniciada, ela pode continuar no servidor mesmo se você fechar o FAV. Reabra o app e confira o andamento antes de começar de novo. O sudo pode pedir a senha novamente.

## 5. Conecte um dispositivo

Abra o primeiro perfil criado durante a instalação. No mesmo dispositivo, salve o arquivo `.conf` e importe-o no WireGuard. Em outro dispositivo, você também pode ler o QR code pelo WireGuard se a opção estiver disponível. O arquivo e o código contêm uma chave privada. Não os publique.

Ative o túnel no WireGuard e teste a conexão. Para cada novo dispositivo, escolha **Adicionar peer** nos detalhes do servidor e importe um perfil próprio.

## IPv6 e proteção da conexão

Os perfis v2 direcionam IPv4 e IPv6 para o túnel. Se o FAV não puder verificar a delegação de um prefixo `/64` e a rota de retorno, ele usará endereços IPv6 locais (ULA) e o servidor rejeitará o tráfego IPv6 do túnel.

Mesmo após uma troca de chaves, o FAV não pode verificar as rotas do dispositivo nem bloquear conexões fora da VPN. Se precisar desse bloqueio, configure e teste o recurso em cada dispositivo. No Android, procure as opções de VPN sempre ativa e de bloqueio de conexões sem VPN para o WireGuard.
