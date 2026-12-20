# Yerel veri şeması v3

- `products`: ürün adı, marka, kategori, varyant, ambalaj miktarı/birimi, barkod ve not.
- `lists`: kullanıcı alışveriş listeleri.
- `list_items`: liste kalemleri, miktar/birim ve bekliyor/sepette/alındı/vazgeçildi durumu. `alındı` durumu yalnızca stok aktarım transaction'ı ile atanır.
- `stock_batches`: parti bazlı stok, miktar/birim, satın alma tarihi, STT/TETT türü ve tarihi, lot, konum, satıcı ve fiilî ödenen tutar.
- `stock_movements`: stok girişi, satın alma, tüketim ve iade hareketleri.
- `price_observations`: kullanıcı tarafından girilen fiyat, satıcı, kaynak türü/URL, zaman damgası, paket miktarı ve birim. Birim fiyat kayıtlı paket miktarı üzerinden hesaplanarak gösterilir; otomatik fiyat araştırması yapılmaz.

SQLite yabancı anahtarları etkinleştirilir. Para, `amount_minor` / `actual_price_minor` (kuruş gibi en küçük para birimi) alanında tamsayı olarak tutulur. Stok miktarları pozitif ondalık değerlerdir; para hesabı kayan noktalı değerle saklanmaz.

## Migration

- v1 → v2: stok partisine satıcı ve fiilî fiyat alanları eklenir.
- v2 → v3: stok partisine `expiry_type` eklenir. Eski kayıtların tarih türü, geçmiş bilgi uydurulmaması için `belirtilmemiş` olur.

Migration işlemleri gerçek Flutter/SQLite test ortamında henüz çalıştırılarak doğrulanmamıştır.
