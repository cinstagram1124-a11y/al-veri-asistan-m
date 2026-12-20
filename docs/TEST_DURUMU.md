# Test ve kabul durumu — 0.5.0+5

| Kontrol | Durum | Açıklama |
|---|---|---|
| Flutter SDK/Android SDK erişimi | ENGELLENDİ | Çalışma ortamında kurulu değil. |
| `flutter pub get` | TEST EDİLMEDİ | Flutter/Dart bulunmuyor; bağımlılık çözümü doğrulanmadı. |
| `flutter analyze` | TEST EDİLMEDİ | Flutter/Dart bulunmuyor. |
| `flutter test` | TEST EDİLMEDİ | Flutter/Dart bulunmuyor. |
| APK release derlemesi | ENGELLENDİ | Android SDK/Gradle derleme zinciri yok. |
| Gerçek Android kurulum testi | ENGELLENDİ | Fiziksel cihaz/ADB erişimi yok. |
| SQLite v1 → v2 → v3 migration | KOD İNCELEMESİ | Çalıştırılarak doğrulanmadı. |
| Satın alma → stok transaction | KOD İNCELEMESİ | Tek transaction içinde; otomatik çalışma testi yapılmadı. |
| Liste satın alma durumunun korunması | KOD İNCELEMESİ | Normal durum güncellemesiyle `alındı` durumundan dönüş engellendi. |
| Stok tüketim/iade ve hareket geçmişi | KOD İNCELEMESİ | Transaction ve ekran kodu eklendi; çalışma testi yapılmadı. |
| Ambalaj miktarı/birimi | KOD İNCELEMESİ | Form ve model alanları eklendi; analyzer çalıştırılmadı. |
| STT/TETT ayrımı | KOD İNCELEMESİ | Şema v3 ve seçim alanı eklendi; cihaz testi yapılmadı. |
| Manuel fiyat gözlemi/birim fiyat | KOD İNCELEMESİ | Satıcı, fiyat, kaynak URL ve paket miktarı kaydı eklendi; otomatik kaynak bağlantısı yok. |
| TL kuruş dönüşümü/birim fiyat matematiği | TEST KODU EKLENDİ | Flutter testleri yazıldı ancak ortamda çalıştırılamadı. |
| Şifreli yedek | KOD İNCELEMESİ | PBKDF2-SHA256 + AES-256-GCM kodlandı; derleme ve cihaz testi yapılmadı. |
| Yedek geri yükleme | KOD İNCELEMESİ | AEAD, SQLite bütünlük, şema ve tablo kontrolleri kodlandı; çalışma testi yapılmadı. |
| Kamera/barkod | KOD İNCELEMESİ | Kamera izni ve cihaz testi yapılmadı. |
| OCR | KOD İNCELEMESİ | ML Kit Latin tanıma kullanılıyor; Türkçe etiketlerde doğruluk ve çevrimdışı davranış test edilmedi. |
| Dış veri kaynakları | TAMAMLANMADI | Kaynak/lisans/erişim doğrulaması ve adaptörler sonraki aşamada. |

Bu tablo başarılı test iddiası değildir. Kaynak kod derleme ve cihaz testlerinden geçmeden kabul edilmiş ürün sayılamaz.

## 0.5.0 için eklenen ancak henüz çalıştırılamayan kontroller
- Fire/imha kaydında pozitif miktar, zorunlu neden ve mevcut stok sınırı kontrolü.
- Fire/imha miktar düşümü ile hareket geçmişi kaydının tek transaction içinde yapılması.
- Stok ekranında geçmiş tarih ve 7 gün içindeki son tarihleri cihaz tarihine göre sayan uyarı özeti.
- Fiyat gözlemi veya stok geçmişi olan ürünün silinmesinin engellenmesi.

Bu maddeler kod incelemesi seviyesindedir; Flutter testleri çalıştırılmadığından otomatik test sonucu olarak değerlendirilmemelidir.

- Son tarih sınıflandırması: geçmiş gün, bugün, 7. gün, 8. gün, bozuk biçim, imkânsız tarih ve özel uyarı penceresi için testler eklendi; çalıştırılmadı.
- Ürün silme geçmiş kontrolü transaction içine alındı; eşzamanlılık ve foreign-key senaryoları çalıştırılarak test edilmedi.
