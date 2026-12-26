# CNT Masaüstü İstemcisi

[English](README.md) · **Türkçe** · [Kurdî (Kurmancî)](README.ku.md)

**CNT**, **Yeolpumta (YPT)** için geliştirilmiş resmi olmayan (üçüncü parti) bir Flutter masaüstü istemcisidir.

> **Gizlilik Notu:** Uygulama normalde ekranlarda kullanıcı ve grup kurucusu isimlerini gösterir; aşağıdaki ekran görüntülerinde kişisel mahremiyeti ve gizliliği korumak amacıyla tüm isimler arka planla uyumlu şekilde sansürlenmiştir.

---

## Ekran Görüntüleri

### Çalışma Sayacı
![CNT Çalışma Sayacı](docs/screenshots/timer.png)

### Günlük İstatistikler ve Kategori Sıralaması
![CNT İstatistikler](docs/screenshots/stats.png)

### Çalışma Grupları (Keşfet, Ara ve Oluştur)
![CNT Gruplar](docs/screenshots/groups.png)

### Üye Ayrıntıları ve Çalışma Geçmişi
![CNT Üye Ayrıntıları](docs/screenshots/member_detail.png)

---

## Özellikler

- **Hesap ve Kimlik Doğrulama**
  - E-posta + şifre ile giriş ve yerel JWT ile otomatik oturum açma (`shared_preferences`)
  - Uygulama içi 3 adımlı hesap oluşturma (e-posta doğrulama kodu, şifre kuralı kontrolü, 60 bayt rumuz, gruplandırılmış kategori seçimi)
  - Doğrulama kodu ile uygulama içi şifre sıfırlama
  - Onay pencereli kalıcı hesap silme
- **Çalışma Sayacı ve İstatistikler**
  - Ders bazlı sayaç başlatma/durdurma ve kesintiye karşı güvenli oturum kurtarma
  - Günlük toplam süre, en uzun oturum, eklenen süre, ders dağılımı ve günlük ülke/kategori sıralaması
- **Çalışma Grupları ve Üye İstatistikleri**
  - Gruplara göz atma, arama, katılma ve ayrılma
  - Şifreli gruplar ve dinamik sorulu / rumuz kurallı onay gerektiren gruplara katılma
  - Yeni grup oluşturma (başlık doğrulama, kategori, kurallar, günlük hedef saat, üye limiti, isteğe bağlı şifre, onay ayarı ve özel katılım soruları)
  - Üye anlık çalışma durumu, günlük/haftalık/aylık toplamlar, ay bazlı çalışma geçmişi ve dürtme (nudge) gönderme
- **Grup Sohbeti**
  - Metin ve görsel mesajları, yanıtlama, emoji tepkisi ekleme/kaldırma, kendi mesajını silme ve okunmamış kırmızı nokta göstergesi
- **Windows Masaüstü Entegrasyonu**
  - Küçültünce veya kapatınca sistem tepsisinde arka planda çalışma
  - İsteğe bağlı Windows açılışında otomatik başlatma
  - Sunucu bildirimleri ve okunmamış grup mesajları için Windows masaüstü bildirimleri
  - Tek tıkla kalıcı bildirim temizleme ve tüm ayarların toplandığı **`(i)` Bilgi ve Ayarlar** menüsü (iletişim e-postası, TR/KU/EN dil seçimi, arka plan/bildirim ayarları, hesap silme)
  - Çoklu dil desteği: **Türkçe**, **Kurdî (Kurmancî)**, **English**

---

## Önemli Notlar

- **CNT**, **Yeolpumta (YPT) üçüncü parti istemcisidir**; Pallo Inc. veya YPT hak sahipleri ile resmi bir bağı yoktur.
- Kişisel hesap kullanımı içindir ve `pi.tgclab.com` / `picf.tgclab.com` uç noktalarıyla haberleşir. Sunucu davranışları önceden haber verilmeden değişebilir.
- Sunucu tarafındaki teknik yetersizlikler dolayısıyla siz başkalarını (mobil cihazları) başarıyla dürtebilirsiniz; fakat mobil cihazlar veya bu CNT istemcisi size dürtme bildirimi gönderemez.
- İletişim: `forcnt.clone414@slmail.me` (uygulama içindeki `(i)` menüsünde kopyalama butonuyla birlikte yer alır).

---

## İndirme (Windows)

Tek dosyalık Windows x64 kurulum paketini (`CNT-Desktop-Setup.exe`) [GitHub Releases](https://github.com/marigolf/CNT/releases/latest) sayfasından indirebilirsiniz.

---

## Kaynak Koddan Derleme ve Test

```bash
flutter pub get
flutter analyze --no-fatal-infos
flutter test
flutter build windows --release
```

Windows Release çıktısı `build/windows/x64/runner/Release/` altında üretilir; Inno Setup kurulum betiği `windows/installer/ypt_client.iss` dosyasındadır.

## Lisans

[MIT](LICENSE)
