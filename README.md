# Ev Asistanım — geliştirme teslimatı 0.5.0

Bu depo, şartname v2.5 temel alınarak geliştirilen Flutter/Android kaynak projesidir. Bu sürüm **nihai ve doğrulanmış APK değildir**.

## Bu sürümdeki işlevler
- Flutter Material 3 Türkçe uygulama kabuğu.
- Cihazda SQLite veritabanı, ürün kaydı/arama/düzenleme.
- Ürün varyantı, ambalaj miktarı/birimi ve barkod alanları.
- Birden fazla alışveriş listesi ve liste kalemi yönetimi.
- Satın alınan liste kalemini kullanıcı seçimiyle stok partisine aktarma; tekrar satın alma ve vazgeçilmiş kalemden aktarım engellenir.
- Satıcı, fiilî ödenen fiyat, lot, STT/TETT türü ve tarihi kaydı.
- Stok partisi girişi, tüketim, iade ve gerekçeli fire/imha hareketleri; miktar sınırları kontrol edilir.
- Stok hareket geçmişini görüntüleme; sıfırlanmış partiler geçmişe erişim için korunur.
- STT ve TETT geçmiş tarihlerini ayrı sayan, 7 günlük yaklaşan tarih penceresini takvim günü bazında değerlendiren yerel stok özeti. Tarih alanı bozuksa geçerli tarih gibi sınıflandırılmaz; bu özet bildirim göndermez.
- Kullanıcı tarafından fiyat gözlemi kaydetme; satıcı, fiyat, tarih, kaynak URL ve ambalaj miktarı üzerinden birim fiyat görüntüleme. TL tutarı kuruş cinsinden tamsayıya dönüştüren doğrulama ve birim fiyat hesaplayıcısı.
- SQLite v1 → v2 → v3 migration kodu.
- Ürün silme ve geçmiş kontrolü aynı SQLite transaction içinde yürütülür; geçmişi olan ürün silinmez.
- PBKDF2-SHA256 ile parola tabanlı anahtar türetme ve AES-256-GCM ile şifreli yedek/geri yükleme kodu.
- Geri yüklemeden önce parola/AEAD doğrulaması, SQLite bütünlük kontrolü, şema sürümü ve zorunlu tabloların kontrolü.
- Kamera üzerinden barkod tarama entegrasyonu.
- Kamera fotoğrafından ML Kit Latin metin tanıma; çıktı kullanıcı tarafından düzenlenebilir not alanına aktarılır.

## Güvenlik ve veri notları
- Yedek parolası uygulamada saklanmaz. Kullanıcı en az 12 karakterli güçlü parolayı güvenli biçimde saklamalıdır; parola kaybolursa yedek kurtarılamaz.
- Yedek dosyası AES-GCM kimlik doğrulamalı şifreleme ile korunur. Uygulama kodu henüz Flutter ile derlenmedi ve cihazda güvenlik testi yapılmadı.
- Android Keystore tabanlı cihaz anahtarı yönetimi henüz uygulanmadı.
- Geri yükleme mevcut yerel verinin yerine yedek veriyi koyar. Geri yüklemeden önce mevcut verinin ayrıca yedeklenmesi gerekir.
- SQLite veritabanı şu an uygulama içi şifreli değildir; şifreleme yalnızca dışa aktarılan yedek dosyasına uygulanır.

## Henüz tamamlanmamış kapsam
- Android Keystore ve yedek geri yükleme kesinti senaryolarının cihaz testi.
- SQLite migration, satın alma/stok transaction, iade/tüketim ve yedekleme için otomatik entegrasyon testleri.
- Türkçe OCR doğruluk ve cihaz uyumluluk testi.
- Open Food Facts ve Türkiye/AB resmî güvenlik-mevzuat kaynakları entegrasyonları, satıcı fiyat API'leri ve otomatik fiyat araştırması. Fiyat gözlemi ekranı yalnızca kullanıcı tarafından girilen kayıtları gösterir.
- P2 menşe/mevsimsellik, dayanıklılık değerlendirmesi, tüketim tahmini ve sepet optimizasyonu.

## Geliştirme ortamı ve yerelde çalıştırma
Flutter/Dart SDK, Android Studio/Android SDK ve Android lisansları gereklidir. Paket uyumluluğu ilk derlemede kontrol edilmelidir.

```bash
flutter doctor
flutter pub get
flutter analyze
flutter test
flutter run
```

APK üretimi (Android SDK hazır ve kontroller başarılı olduktan sonra):

```bash
flutter build apk --release
```

Fiyat, ürün güvenliği, mevzuat veya satıcı verisi otomatik doğrulanmamaktadır. Barkod taraması ürünün güvenliğini veya içeriğini doğrulamaz. OCR çıktısı kesin bilgi değildir. Test edilmeyen özellik başarılı olarak raporlanamaz.
