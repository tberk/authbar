<p align="center">
  <a href="README.md">English</a> · <a href="README.de.md">Deutsch</a> · <a href="README.zh-Hans.md">简体中文</a> · Türkçe · <a href="README.ja.md">日本語</a>
</p>

<p align="center">
  <img src="docs/images/cover.png" alt="AuthBar: iki faktörlü doğrulama kodları tek tık uzağınızda, Mac’inizin menü çubuğunda" width="100%">
</p>

<h1 align="center">AuthBar</h1>

<p align="center">
  İki faktörlü doğrulama (TOTP) kodları Mac’inizin menü çubuğunda. Touch ID ile kilidi açın, kopyalamak için tıklayın.<br>
  Bilinçli olarak çevrimdışı: hesap yok, bulut yok, ağ erişimi yok.
</p>

<p align="center">
  <a href="https://apps.apple.com/app/authbar/id6840666276?mt=12"><img src="https://img.shields.io/badge/Mac_App_Store-0A84FF?style=for-the-badge&logo=appstore&logoColor=white" alt="AuthBar’ı Mac App Store’dan indirin"></a>
  <a href="https://github.com/tberk/authbar/releases/latest"><img src="https://img.shields.io/badge/.dmg_indir-3A3A3C?style=for-the-badge&logo=apple&logoColor=white" alt=".dmg indir"></a>
</p>

<p align="center">
  <a href="https://github.com/tberk/authbar/releases/latest"><img src="https://img.shields.io/github/v/release/tberk/authbar?label=release" alt="Son sürüm"></a>
  <a href="https://github.com/tberk/authbar/actions/workflows/ci.yml"><img src="https://github.com/tberk/authbar/actions/workflows/ci.yml/badge.svg" alt="CI durumu"></a>
  <a href="LICENSE"><img src="https://img.shields.io/github/license/tberk/authbar" alt="MIT lisansı"></a>
</p>

<p align="center">
  <a href="https://authbar.tberk.com/tr/">Web sitesi</a> ·
  <a href="docs/SECURITY.md">Güvenlik</a> ·
  <a href="docs/PRIVACY.md">Gizlilik</a> ·
  <a href="CONTRIBUTING.md">Katkıda bulunma</a>
</p>

Uygulama ve web sitesi Türkçe olarak kullanılabilir. Bağlantısı verilen
güvenlik, gizlilik ve katkıda bulunma belgeleri ile aşağıdaki ekran
görüntüleri İngilizcedir.

## Yükleme

macOS 27 veya daha yenisini gerektirir.

**Mac App Store:** [AuthBar’ı edinin](https://apps.apple.com/app/authbar/id6840666276?mt=12).
Güncellemeleri App Store sizin için yükler. Apple her sürümü incelediği için
yeni sürümler orada GitHub’dakinden biraz daha geç yayımlanabilir.

**İndirme:** `.dmg` dosyasını
[son sürümden](https://github.com/tberk/authbar/releases/latest) indirin,
AuthBar’ı Uygulamalar klasörüne sürükleyin ve açın. Derlemeler imzalanmış ve
Apple tarafından onaylanmıştır (notarized); her sürümde SHA-256 sağlama
toplamları listelenir.

**Homebrew:**

```sh
brew install --cask tberk/tap/authbar
```

Homebrew önce üçüncü taraf cask’e güvenmenizi isterse
`brew trust --cask tberk/tap/authbar` komutunu çalıştırıp yeniden yükleyin.
Sonraki sürümler `brew upgrade` ile gelir.

## Özellikler

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/panel-dark.png">
  <img src="docs/images/panel-light.png" alt="AuthBar paneli: üzerine gelinen bir hesap kodunu ve geri sayımını gösteriyor, ilk eşleşmenin seçili olduğu bir arama ve kopyalanmış bir kod">
</picture>

- **Yalnızca menü çubuğunda.** Dock simgesi yok, ana pencere yok. Derli toplu
  bir panel için simgeye tıklayın.
- Açmak için **Touch ID veya Mac parolanız.** Kısa bir süre sonra, ayrıca uyku,
  ekran kilidi veya kullanıcı değişikliğinde hemen kilitlenir.
- Güvendiğiniz bir Mac’te gün boyu kod gerekiyorsa **24 saat açık tutun.**
  Panelden başlatın veya uzatın. Varsayılan olarak kapalıdır.
- **Görmek için üzerine gelin, kopyalamak için tıklayın.** Aramak için yazın,
  ilk eşleşmeyi kopyalamak için Return’e basın.
- Google Authenticator dışa aktarımından, kurulum QR kodundan veya kurulum
  anahtarından **hesap ekleyin.**
- Sabitleme, yeniden adlandırma, silme ve sürükleyerek sıralama ile
  **düzenleyin.**
- Şifrelenmiş bir `.authbar` dosyasına **yedekleyin** ya da hesapları Google
  Authenticator aktarma QR kodlarıyla telefonunuza taşıyın.
- **Panoya özen gösterir.** Kopyalanan kodlar pano yöneticilerinden gizlenir,
  Evrensel Pano’ya gönderilmez ve 30 saniye sonra silinir.
- **Temalar:** Sistem, Açık, Koyu, OLED, Matrix, Amber Terminal ve Synthwave.

<details>
<summary>Diğer ekran görüntüleri</summary>
<br>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/windows-dark.png">
  <img src="docs/images/windows-light.png" alt="Google Authenticator dışa aktarımında bulunan hesapların incelenmesi ve Ayarlar penceresi">
</picture>

<img src="docs/images/oled.png" alt="OLED teması: tam siyah üzerinde kendi renkleriyle çerçevelenmiş hesaplar ve kilit ekranı">

<img src="docs/images/matrix.png" alt="Matrix teması: yağan dijital yağmurun üzerinde yeşil, eş aralıklı kodlar ve kilit ekranı">

<img src="docs/images/amber.png" alt="Amber Terminal teması: tarama çizgilerinin üzerinde parlayan kehribar rengi, eş aralıklı kodlar ve kilit ekranı">

<img src="docs/images/synthwave.png" alt="Synthwave teması: neon bir ızgaranın üzerinde pembeden camgöbeğine geçişli kodlar ve kilit ekranı">

</details>

## Hesaplarınızı yedekleyin

> [!IMPORTANT]
> AuthBar eşzamanlama yapmaz. Gizli anahtarlarınız yalnızca bu Mac’in Anahtar
> Zinciri’nde, yalnızca bu aygıta özel olarak saklanır; bu yüzden iCloud Anahtar
> Zinciri’nde yer almaz ve Time Machine’den veya bir geçiş işlemiyle başka bir
> Mac’e geri yüklenmez. Bu Mac’i yedeğiniz olmadan kaybeder veya sıfırlarsanız
> hesaplar da gider.

Şifrelenmiş bir `.authbar` yedeği oluşturun veya hesaplarınızı telefonunuzdaki
Google Authenticator’a taşıyın; servislerinizin kurtarma kodlarını da güvenli
bir yerde saklayın. Güvenlik modelinin tamamı
[docs/SECURITY.md](docs/SECURITY.md) belgesinde anlatılır.

## Katkıda bulunma

[CONTRIBUTING.md](CONTRIBUTING.md); kaynaktan derlemeyi, testleri çalıştırmayı
ve proje düzenini anlatır. Bir güvenlik açığı bildirmek için
[docs/SECURITY.md](docs/SECURITY.md#reporting-a-vulnerability) belgesini izleyin
ve herkese açık bir issue açmayın.

## Lisans

[MIT](LICENSE)
