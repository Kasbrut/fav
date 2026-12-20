# İlk sunucunuz

## 1. Sunucuyu hazırlayın

Yalnızca FAV ve WireGuard için ayırdığınız bir sunucu kullanın. Örneğin bir sanal sunucu (VPS) kiralayabilirsiniz. FAV ağ ayarlarını değiştirir ve SSH erişimini kısıtlayabilir. Bu nedenle önemli hizmetlerinizin çalıştığı bir sunucuyu kullanmayın.

FAV, [VPN](glossary://vpn) kurulumu için Debian 12 ve 13 ile Ubuntu 24.04 ve 26.04 sürümlerini destekler. Sunucunun genel adresi, SSH bağlantı noktası, kullanıcı adı ve parola gerekir. root hesabını veya sudo yetkili bir hesabı kullanın. Önce sağlayıcınızın konsolundan sunucuya erişebildiğinizi doğrulayın.

## 2. WireGuard bağlantı noktasını açın

WireGuard, gelen bağlantılar için bir [UDP bağlantı noktası](glossary://udp-port) kullanır. FAV varsayılan olarak **51820** numarasını önerir. Sağlayıcınızın [güvenlik duvarında](glossary://firewall) ve varsa sunucunun güvenlik duvarında bu bağlantı noktasına gelen UDP trafiğine izin verin. Başka bir numara seçerseniz FAV'a da aynı numarayı girin.

SSH ayrı bir TCP bağlantı noktası kullanır. Bu genellikle 22'dir. Kendi IP adresinizden SSH erişimini açık tutun. Ayrıntılar için **Yardım → Güvenlik duvarı ve bağlantı noktası açma** bölümüne bakın.

## 3. Sunucuyu FAV'a ekleyin

**Sunucular → Sunucu ekle** bölümünde bağlantı bilgilerinizi girin. root hesabıyla bağlanırsanız FAV yeni bir yönetici hesabı oluşturmanızı ister. **Gelişmiş seçenekler** bölümünde WireGuard bağlantı noktasını ve kullanmak istediğiniz özellikleri kontrol edin. **Bağlan ve kur** düğmesine dokunun.

İlk [SSH](glossary://ssh) bağlantısında FAV, sunucu anahtarının [parmak izini](glossary://fingerprint) gösterir. Bu değeri sağlayıcınızın konsolundaki değerle karşılaştırın. Yalnızca ikisi eşleşiyorsa onaylayın. FAV onayladığınız parmak izini kaydeder ve değişirse sizi uyarır.

## 4. Kurulumu takip edin

FAV sunucuyu denetler ve kurulumu başlatır. Sunucuda başlayan kurulum, bağlantı kesilse bile devam edebilir. Durumu kontrol etmek için FAV'ı yeniden açın. sudo için parolanızı tekrar girmeniz gerekebilir.

Kurulum sonunda uyarıları okuyun. Özellikle WireGuard bağlantı noktasına erişilebildiğini ve SSH ile hâlâ oturum açabildiğinizi doğrulayın.

## 5. İlk cihazınızı bağlayın

FAV kurulum sırasında ilk profili oluşturur. Profili FAV'da açın. Bu cihazda kullanmak için `.conf` dosyasını kaydedip WireGuard uygulamasına aktarın. Başka bir cihazda kullanacaksanız o cihazdaki WireGuard uygulamasıyla profildeki QR kodunu tarayabilirsiniz.

Dosya da QR kodu da özel anahtar içerir. Bunları başkalarıyla paylaşmayın. WireGuard'da tüneli açıp bağlantıyı kontrol edin. Her yeni cihaz için sunucu ayrıntılarında **Eş ekle** seçeneğini kullanın.

## IPv6 ve bağlantı kesildiğinde koruma

Yeni profiller hem IPv4 hem de IPv6 trafiğini tünele yönlendirir. IPv6'nın çalışması için FAV'ın, sağlayıcının sunucuya bir `/64` ağı tahsis ettiğini ve dönüş yolunun çalıştığını doğrulaması gerekir. Aksi durumda tünelde yerel IPv6 adresleri (ULA) kullanılır ve sunucu IPv6 trafiğini reddeder.

Profili içe aktarmak veya el sıkışmanın başarılı olması tüm trafiğin VPN üzerinden geçtiğini kanıtlamaz. Hedef cihazda hangi rotaların kullanıldığını ve tünel durduğunda ne olduğunu kontrol edin. Android cihazınız destekliyorsa VPN'i her zaman açık tutabilir ve VPN olmadan bağlantıları engelleyebilirsiniz. Bu ayarları cihazda sınayın.
