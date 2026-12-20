# Ev Asistanım — geliştirme kaydı

**Şartname:** v2.5  
**Kaynak sürümü:** 0.5.0+5  
**Teslim durumu:** Geliştirme sürümü; nihai ürün veya doğrulanmış APK değildir.

## Bu geliştirme diliminde tamamlanan kod değişiklikleri
- Son tarih sınıflandırması ayrı, saf bir yardımcı fonksiyona taşındı; takvim günü bazında STT/TETT geçmişi, 7 gün içinde yaklaşan tarih ve geçersiz tarih ayrımı yapılıyor.
- Stok ekranındaki özet STT ve TETT geçmişlerini ayrı gösteriyor; yalnızca miktarı pozitif partiler sayılıyor.
- Son tarih sınıflandırmasının sınır günleri, geçersiz takvim tarihleri ve özel uyarı penceresi için test kodları eklendi.
- Ürün silme geçmiş kontrolü ve silme işlemi tek transaction içine alındı; silinen satır sayısı kontrol ediliyor.
- Ürün formuna ambalaj miktarı ve birimi eklendi; pozitif miktar doğrulaması yapılıyor.
- SQLite şeması v3'e çıkarıldı. Stok partilerinde STT/TETT türü ile tarih ayrı tutuluyor; eski kayıtlar `belirtilmemiş` olarak taşınıyor.
- Satın alınmış liste kaleminin durumunun normal durum güncellemesiyle geri alınması ve tekrar stoğa aktarılması engellendi.
- Vazgeçilmiş liste kaleminin satın alma akışına aktarılması engellendi.
- Liste, stok, ambalaj ve fiyat girdilerinde pozitiflik/sonluluk kontrolleri güçlendirildi.
- Stok iadesi, tüketim ve gerekçeli fire/imha hareketleri stok miktarıyla atomik transaction içinde kaydedilir; stok hareket geçmişi ekrandan görüntülenebilir.
- Stok ekranında geçmiş tarihli ve önümüzdeki 7 gün içinde tarihi gelen partiler için yerel uyarı özeti gösterilir. Bu özellik bildirim göndermez; ekran açıldığında cihaz tarihine göre hesaplanır.
- Ürün silme işlemi hem stok partisi hem fiyat gözlemi geçmişi varsa engellenir; geçmiş kayıtların kazara kaybı önlenir.
- Sıfırlanmış stok partileri silinmeden korunur ve geçmiş ekranında erişilebilir.
- Yedek geri yüklemede dosya boyutu, AEAD, SQLite integrity_check, şema sürümü ve gerekli tablo kontrolleri eklendi.
- Ürün modelinin ambalaj miktarı/birimi için round-trip testi genişletildi.

## Açık P0 işleri
1. Android Keystore/cihaz güvenli alanı kararı ve uygulaması.
2. Yedek oluşturma/geri yükleme, yanlış parola, bozuk dosya, iptal ve kesinti senaryolarının gerçek Android cihazda test edilmesi.
3. SQLite v1 → v2 → v3 migration, satın alma transaction, stok iade/tüketim ve yedekleme için çalıştırılabilir otomatik testler.
4. STT/TETT için arka plan/planlanmış bildirimler ve bildirim izinleri; mevcut uyarı yalnızca stok ekranında görünür.
5. Barkod biçimleri ve Türkçe OCR doğruluğunun hedef cihazlarda doğrulanması.
6. Otomatik satıcı fiyatı erişimi ve fiyat gözlemlerinin güncellik/eskime politikası.
7. Erişilebilirlik, hata akışları ve gerçek cihaz performans testleri.

## P1/P2
P1 dış katalog, resmî güvenlik/mevzuat ve fiyat kaynakları henüz bağlanmadı. Kaynak lisansları, erişim yöntemleri, Türkiye kapsamı ve güncellik politikaları doğrulanmadan entegrasyon etkinleştirilmeyecek. P2 değerlendirme ve tahmin özellikleri henüz uygulanmadı.

## Teknik doğrulama sınırı
Bu çalışma ortamında Flutter, Dart, Gradle ve Android SDK/ADB bulunmadığı için `flutter pub get`, `flutter analyze`, `flutter test`, APK derlemesi ve fiziksel cihaz testi yürütülemedi. Dolayısıyla derlenebilirlik ve çalışma durumu henüz doğrulanmış değildir. Yeni eklenen şifreleme ve dosya seçici API'leri de derlenip çalıştırılarak doğrulanmamıştır.
