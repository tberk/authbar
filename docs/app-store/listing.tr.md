# App Store listing: Turkish

Locale `tr`. Everything not listed here, including the name, is the same as in
[listing.md](listing.md).

### Subtitle (30)

```
2FA kodları menü çubuğunuzda
```

### Promotional text (170)

```
İki faktörlü kodlarınız menü çubuğunda, bir tık uzağınızda. Touch ID ile açılır, her şey bu Mac’in Anahtar Zinciri’nde kalır. Ağ erişimi yok, hesap yok, izleme yok.
```

### Keywords (100, comma-separated, no spaces after commas)

```
doğrulama,iki faktörlü,authenticator,totp,mfa,otp,tek kullanımlık,şifre,güvenlik,touch id,kimlik
```

### Description (4000)

```
AuthBar, iki faktörlü doğrulama kodlarınızı Mac’inizin menü çubuğunda tutar. Simgeye tıklayın, Touch ID ile kilidi açın ve kodu tek tıklamayla kopyalayın. Telefon aramak yok, pencereler arasında kaybolmak yok.

TEK TIKLAMAYLA KOPYALAYIN
• Güncel kodu ve 30 saniyelik geri sayımı görmek için hesabın üzerine gelin.
• Kopyalamak için tıklayın. Ya da yazarak arayın, ilk eşleşmeyi kopyalamak için Return’e basın.
• En çok kullandığınız hesapları sabitleyin, yeniden adlandırın ve sürükleyerek sıralayın.

HESAPLARINIZI GETİRİN
• Hesaplarınızı Google Authenticator’dan aktarın. Dışa aktarma QR kodlarını tarayın, bulunan hesapları inceleyin, sonra ekleyin.
• Mac’inizin kamerasıyla bir kurulum QR kodu tarayın veya kurulum anahtarını yazın.
• SHA-1, SHA-256 ve SHA-512, 6 veya 8 hane ve özel süreler desteklenir.

GİZLİLİK ÖN PLANDA
• Açmak için Touch ID veya Mac parolanız gerekir. AuthBar, seçtiğiniz sürenin sonunda (30 saniye ile 5 dakika arası) ve Mac’iniz uyku durumuna geçtiğinde, ekran kilitlendiğinde veya kullanıcı değiştirdiğinizde hemen kilitlenir.
• Güvendiğiniz bir Mac’te gün boyu kod mu gerekiyor? AuthBar’ı 24 saat açık tutun, gerekirse uzatın. Varsayılan olarak kapalıdır.
• Gizli anahtarlar yalnızca bu Mac’in Anahtar Zinciri’nde, yalnızca bu aygıta özel olarak saklanır; iCloud ile asla eşzamanlanmaz.
• Ağ erişimi hiç yok. Hesap yok, analiz yok, izleme yok.
• Kopyalanan kodlar pano yöneticilerinden gizlenir, Evrensel Pano’ya gönderilmez ve 30 saniye sonra silinir.
• Kodlar, macOS’in desteklediği ölçüde ekran görüntülerine ve ekran paylaşımına karşı korunur.

YEDEKLER SİZİN KONTROLÜNÜZDE
Hiçbir şey eşzamanlanmadığı için AuthBar yedeklemeyi kolaylaştırır:
• Şifrelenmiş bir yedek dosyası kaydedin (parola ifadenizle AES-256) ve bu Mac’te veya yeni bir Mac’te geri yükleyin.
• Ya da hesaplarınızı Google Authenticator aktarma QR kodlarıyla telefonunuza taşıyın.
Her dışa aktarma işleminde yeniden Touch ID istenir.

KENDİ TARZINIZA UYDURUN
Sistem görünümünü izleyin veya bir tema seçin: Açık, Koyu, tam siyah üzerinde renkli çerçeveleriyle OLED, yeşil kodları ve yağan dijital yağmuruyla Matrix, parlayan kehribar rengi ekranıyla Phosphor ya da ışıldayan bir ızgara üzerindeki neon kodlarıyla Synthwave.

DİLLER
Türkçe, İngilizce, Almanca, Basitleştirilmiş Çince ve Japonca.

AuthBar yalnızca menü çubuğunda yaşar: Dock simgesi yok, ana pencere yok. İsterseniz oturum açılırken başlar; kodlarınız hep bir tık uzağınızda olur.

AuthBar açık kaynaklıdır: github.com/tberk/authbar
```

### What's New in 1.5.0 (4000)

```
1.0’dan bu yana ilk güncelleme: yeni bir görünüm, yeni temalar ve AuthBar’ı gün boyu açık tutma seçeneği.

24 saat açık tutun
• Güvendiğiniz bir Mac’te mi çalışıyorsunuz? AuthBar’ın kilidini 24 saat açık tutun. Panelin altından veya Ayarlar › Genel bölümünden başlatabilirsiniz. Varsayılan olarak kapalıdır.
• Panel ne kadar süre kaldığını gösterir. Bir gün veya daha az kaldığında 24 saat daha uzatabilirsiniz.
• Şimdi Kilitle, kullanıcı değiştirme ve AuthBar’dan çıkma bu süreyi her zaman sonlandırır.

Yeni tasarım
• Hesaplar artık kutular hâlinde gösteriliyor, böylece panele daha fazlası sığıyor. Listeyi mi tercih ediyorsunuz? Ayarlar › Genel bölümünden geri dönebilirsiniz.
• Üç yeni tema: tam siyah üzerinde renkli çerçeveleriyle OLED, parlayan kehribar rengi ekranıyla Phosphor ve ışıldayan bir ızgara üzerindeki neon kodlarıyla Synthwave. Matrix’te daha derin bir dijital yağmur ve parlayan kodlar var.
• Açık ve Koyu temalar, artan kontrastla daha kolay okunuyor.
• Bir vurgu rengi ve kendi renkleri olan bir menü çubuğu simgesi seçin.
• Ayarlar artık düzenli bölümlere ayrıldı ve paneldeki dişli simgesinden açılıyor.

Diller
• Artık Türkçe, Almanca, Basitleştirilmiş Çince ve Japonca kullanılabilir.

Güvenlik ve güvenilirlik
• Kodlar ve aktarma QR kodları ekran kaydına karşı ek korumaya sahip.
• Otomatik kilitleme, Ayarlar açıkken de çalışmaya devam eder.
• Touch ID istenirken Mac’iniz kilitlenir veya uyku durumuna geçerse AuthBar kilitli kalır.
• Kaydetme yarıda kesilirse içe aktarma güvenle sürdürülebilir; hasarlı QR kodları reddedilir.
• AuthBar, eksik bir hesap listesini dışa aktarmadan önce sizi uyarır.
• Tarayıcı ve Dışa Aktar pencereleri artık diğer uygulamaların arkasında açılmıyor.
```
