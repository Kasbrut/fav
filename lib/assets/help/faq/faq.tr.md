# Sık sorulan sorular

## VPN ne işe yarar?

VPN, cihazınızla sunucu arasında şifreli bir tünel kurar. Bu tünel üzerinden ziyaret ettiğiniz siteler genellikle sunucunun IP adresini görür.

## Neden kendi sunucuma ihtiyacım var?

FAV sunucu sağlamaz. WireGuard'ı sizin yönettiğiniz bir sunucuya kurar. Sunucunun nerede olacağını ve hangi cihazların bağlanabileceğini siz belirlersiniz.

Sunucu sağlayıcısı ve sunucuyu yöneten kişiler, bağlandığınız IP adreslerini ve aktarılan veri miktarını görebilir. VPN sizi anonim yapmaz. VPN kullanırken de HTTPS'yi tercih edin.

## Ne kadar öderim?

FAV ücretsizdir. Sunucu kiralarsanız ücret sağlayıcınızın tarifesine bağlıdır. Genel IP adresinin ve ihtiyacınız olan veri trafiğinin fiyata dahil olup olmadığını kontrol edin.

## FAV parolamı kaydediyor mu?

FAV, SSH veya sudo parolasını gerektiğinde sorar ve kalıcı olarak kaydetmez. SSH sıkılaştırması kapalı olsa bile kurulum sırasında kendine ait bir SSH anahtarı oluşturur. Özel anahtar cihazınızın güvenli depolama alanında saklanır.

## FAV'ı yeni bir cihaza nasıl taşırım?

**Ayarlar → Yedekleme ve geri yükleme** bölümünde şifreli bir yedek oluşturun. `.favbackup` dosyasını yeni cihaza aktarın ve henüz veri içermeyen bir FAV kurulumunda geri yükleyin. Bunun için yedek parolasına ihtiyacınız olacak.

Sunucu taşınmaz. Bundan sonra sunucuyu yalnızca yeni cihazdan yönetin. FAV iki cihazdaki değişiklikleri eşitlemez.

## VPN'i nasıl açarım?

FAV'da cihazınızın profilini açın. `.conf` dosyasını WireGuard uygulamasına aktarın ve tüneli orada etkinleştirin. Başka bir cihaza aktarıyorsanız o cihazdaki WireGuard uygulamasıyla FAV'daki QR kodunu da tarayabilirsiniz. VPN bağlantısını WireGuard kurar.

## SSH sıkılaştırması neyi değiştirir?

**Gelişmiş seçenekler** bölümündeki SSH sıkılaştırması varsayılan olarak kapalıdır. Açarsanız FAV anahtarla oturum açmayı sınar, SSH üzerinden root olarak veya parolayla girişi kapatır ve art arda başarısız giriş denemelerini engellemek için fail2ban kurar.

Bu değişiklik tüm sunucuyu etkiler. Önce kendi genel SSH anahtarınızı ekleyin ve sağlayıcınızın konsoluna erişebildiğinizden emin olun. Bir adım başarısız olursa hangi giriş yöntemlerinin çalıştığını kontrol edin.

## Sunucuyu nasıl kaldırırım?

Sunucu menüsünden **Sunucuyu kaldır** seçeneğini açın. Önce FAV olmadan da sunucuda oturum açabildiğinizi doğrulayın.

- **FAV bağlantısını kes ve kaldır** sunucudan FAV'ın SSH anahtarını siler. VPN çalışmaya devam eder.
- **Sunucudan VPN ve hizmetleri kaldır** ayrıca FAV'ın yapılandırdığı hizmetleri kaldırır. Paketler ve kullanıcı hesabı kalır. İlgili seçenek varsa SSH sıkılaştırmasını da geri alabilirsiniz.
- **Sunucuya bağlanmadan unut** yalnızca cihazdaki kaydı siler. FAV'ın SSH anahtarı da dahil olmak üzere sunucudaki her şey yerinde kalır.

Bu işlemler sunucu aboneliğinizi sonlandırmaz.

## Bir sorunu nasıl bildirebilirim?

**Yardım** bölümünde hata kodunu arayın. Çözüm bulamazsanız **Bir sorun bildir** seçeneğini açın. GitHub'da yayımlamadan önce taslağı ve eklemeyi seçtiğiniz tanılama verilerini inceleyin. Kişisel bilgileri çıkarın. Parolaları, anahtarları, QR kodlarını veya profil dosyalarını asla paylaşmayın.

## IPv6 trafiğine ne olur?

Yeni profiller hem IPv4 hem de IPv6 trafiğini tünele yönlendirir. FAV, sağlayıcının sunucuya bir IPv6 `/64` ağı tahsis ettiğini ve dönüş yolunun çalıştığını doğrulayamazsa sunucu tünelden gelen IPv6 trafiğini reddeder. Tek başına genel bir IPv6 adresi yeterli değildir.

FAV sunucu yapılandırmasını ve oluşturduğu profili denetler. Trafiğin tünelden geçtiğini ve bağlantı kesildiğinde ne olduğunu hedef cihazda ayrıca kontrol edin.

## Her cihaz için ayrı bir profil gerekir mi?

Evet. Her yeni cihaz için **Eş ekle** seçeneğini kullanın. Böylece tek bir cihazın erişimini iptal edebilirsiniz. QR kodu ve `.conf` dosyası özel anahtar içerir. Bunları yalnızca kullanacağınız cihaza aktarın.

## Tünel açıkken neden internete giremiyorum?

WireGuard'da son el sıkışma zamanına bakın. Yakın zamanda el sıkışma olmadıysa sunucu adresini, UDP bağlantı noktasını ve hem sağlayıcının hem sunucunun güvenlik duvarı kurallarını kontrol edin.

El sıkışma gerçekleştiyse sunucunun internet bağlantısını ve yönlendirme kurallarını inceleyin. Sorun yalnızca alan adlarıyla ilgiliyse profildeki DNS sunucularını kontrol edin.

## Telefonumu kaybedersem ne yapmalıyım?

Kaybolan cihazın eş kaydını iptal edin. O cihazda FAV da kuruluysa cihazın sunucuya SSH erişimini de kaldırın.

Yedeği geri yüklerken FAV'ın SSH anahtarlarını değiştirebilirsiniz. Ayrı bir seçenek olan **Tüm eşleri iptal et**, iki kez onay verdikten sonra erişilebilen sunuculardaki diğer tüm cihazların da VPN erişimini keser. Buna yedekten sonra eklenen cihazlar da dahildir. Ardından işlemi tamamlanmayan sunucuları kontrol edin.

## FAV hangi paketleri günceller?

**Güncellemeleri yönet** bölümünde **Yalnızca FAV paketleri** seçeneği, planı FAV'ın kullandığı kurulu paketlerle sınırlar. Diğer hizmetler de bu paketlere bağlı olabilir. **Tüm sistem** seçeneği, APT'nin güncelleyebildiği diğer kurulu paketleri de kapsar.

Onaylamadan önce listeyi gözden geçirin. Güncelleme sırasında hizmetler kesintiye uğrayabilir. Sunucunun yeniden başlatılması gerekirse bunu sizin yapmanız gerekir.
