# Perguntas frequentes

## Para que serve uma VPN?

O WireGuard criptografa o tráfego entre o dispositivo e o servidor da VPN. Quando você navega pelo túnel, os sites geralmente veem o IP do servidor. Continue usando HTTPS para proteger a conexão até o site.

## Por que preciso de um servidor próprio?

O FAV instala o WireGuard em um servidor que você administra. Você escolhe onde hospedá-lo e quem pode se conectar. O FAV não oferece hospedagem. O provedor e os administradores podem ver os IPs de destino, os horários e o volume de tráfego. Ter uma VPN própria não garante anonimato.

## Quanto custa manter a VPN?

O FAV é gratuito. Se alugar um servidor, confira o preço da hospedagem, a franquia de tráfego e o valor cobrado pelo excedente. Alguns provedores cobram à parte pelo IP público.

## O FAV salva minhas senhas e chaves?

O FAV só usa as senhas de SSH e sudo durante a operação. A chave SSH privada do FAV e os perfis do WireGuard ficam no armazenamento seguro do dispositivo. O backup criptografado pode incluir essas chaves e perfis. Proteja o arquivo e guarde a senha separadamente.

## Como trocar de dispositivo sem reinstalar a VPN?

Em **Configurações → Backup e restauração**, crie um arquivo `.favbackup` criptografado. Transfira o arquivo com segurança e restaure o backup em uma instalação do FAV sem dados. Verifique o acesso a cada servidor. Depois, use apenas um dispositivo para administrá-los, pois os dados locais não são sincronizados.

## Onde ativo a VPN?

O FAV prepara o perfil. Para se conectar, abra o perfil do peer no FAV e siga as instruções de importação. No app WireGuard, importe o arquivo `.conf` ou leia o QR code com outro dispositivo e ative o túnel.

## O que muda com o reforço de segurança do SSH?

Essa opção desativa o acesso SSH por senha e o acesso SSH como root em todo o servidor. Também limita as tentativas de acesso malsucedidas. O FAV testa o acesso por chave antes da alteração. Confira se os outros administradores também têm uma chave e mantenha acesso ao console de recuperação.

## O que acontece se eu remover um servidor?

No menu do servidor, escolha **Remover servidor**. Para remover a VPN, marque **Remover VPN e serviços do servidor**. Antes, confira como vai acessar o servidor por SSH. Se a opção estiver disponível, você também pode desfazer o reforço de segurança do SSH.

**Desconectar o FAV e remover** retira a chave SSH do FAV e mantém a VPN ativa. **Esquecer sem acessar o servidor** apaga apenas os dados locais. A chave continua autorizada no servidor. Nenhuma dessas ações cancela a hospedagem.

## Como relato um erro?

Procure o código em **Ajuda**. Se o problema persistir, escolha **Relatar um problema**. Revise o rascunho antes de abrir o GitHub. Os relatos são públicos. Remova os dados pessoais e nunca anexe chaves, perfis ou backups. Para uma falha de segurança, use o canal privado do projeto.

## O que acontece com o tráfego IPv6?

Os perfis v2 encaminham o tráfego IPv4 e IPv6 pelo túnel por padrão. Para dar acesso à internet por IPv6, o FAV precisa verificar se o provedor delegou um prefixo `/64` e se o tráfego de retorno chega ao servidor. Caso contrário, o servidor rejeita o tráfego IPv6 do túnel. Ter um endereço IPv6 público não basta.

O FAV não verifica as rotas do dispositivo. Para impedir conexões fora da VPN quando o túnel parar, configure e teste o bloqueio no dispositivo.

## Posso usar o mesmo perfil em dois dispositivos?

Crie um peer para cada dispositivo. Se dois dispositivos usarem a mesma chave, a conexão de um pode interromper a do outro. O QR code e o arquivo `.conf` contêm uma chave privada. Se outra pessoa obtiver uma cópia, revogue o peer e crie outro.

## O túnel está ativo. Por que estou sem internet?

No WireGuard, confira o horário da última troca de chaves após tentar abrir um site. Se não houver troca recente, verifique o endereço, a porta UDP e os firewalls do provedor e do servidor. Se houver, confira o DNS do perfil e a conexão do servidor com a internet.

## Perdi o celular. Como removo os acessos dele?

Revogue o peer do celular. Se o FAV estava instalado nele, remova também a chave SSH do FAV e mantenha outra forma de acesso. Ao restaurar um backup, você pode substituir as chaves SSH e, após duas confirmações, revogar **todos** os peers dos servidores acessíveis, inclusive os criados após o backup. Confira separadamente os servidores que ficaram offline.

## Quais pacotes o FAV pode atualizar?

Você pode atualizar apenas os pacotes usados pelo FAV ou incluir o sistema inteiro. Outros serviços podem depender dos mesmos pacotes. Revise o plano do APT antes de confirmar. Alguns pacotes podem ficar pendentes. Se for preciso reiniciar o servidor, faça isso manualmente.
