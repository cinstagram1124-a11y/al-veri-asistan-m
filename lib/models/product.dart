/// Menşe değerleri. Etikette bilgi yoksa "bilinmiyor" kalır; uygulama tahmin etmez.
const List<String> kOriginValues = ['yerli', 'ithal', 'bilinmiyor'];

class Product {
  const Product({
    this.id,
    required this.name,
    this.brand = '',
    this.category = 'Diğer',
    this.variant = '',
    this.packageAmount,
    this.packageUnit = 'adet',
    this.barcode = '',
    this.notes = '',
    this.origin = 'bilinmiyor',
    this.manufacturer = '',
    this.isRegional = false,
    this.province = '',
    this.ingredientsText = '',
    this.ingredientsConfirmed = false,
  });

  final int? id;
  final String name, brand, category, variant, packageUnit, barcode, notes;
  final double? packageAmount;

  /// 'yerli', 'ithal' ya da 'bilinmiyor'.
  final String origin;
  final String manufacturer;

  /// Kullanıcı ürünü yöresel olarak işaretler. Coğrafi işaret listesi tutulmaz.
  final bool isRegional;
  final String province;

  /// Kullanıcının düzelttiği içindekiler metni. Analiz yalnızca bu metinden yapılır.
  final String ingredientsText;

  /// Kullanıcı içindekiler metnini onayladı mı. Onaysız ürün önerilmez.
  final bool ingredientsConfirmed;

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name.trim(),
        'brand': brand.trim(),
        'category': category,
        'variant': variant.trim(),
        'package_amount': packageAmount,
        'package_unit': packageUnit,
        'barcode': barcode.trim(),
        'notes': notes.trim(),
        'origin': origin,
        'manufacturer': manufacturer.trim(),
        'is_regional': isRegional ? 1 : 0,
        'province': province.trim(),
        'ingredients_text': ingredientsText.trim(),
        'ingredients_confirmed': ingredientsConfirmed ? 1 : 0,
      };

  factory Product.fromMap(Map<String, Object?> m) => Product(
        id: m['id'] as int,
        name: m['name'] as String,
        brand: (m['brand'] ?? '') as String,
        category: (m['category'] ?? 'Diğer') as String,
        variant: (m['variant'] ?? '') as String,
        packageAmount: (m['package_amount'] as num?)?.toDouble(),
        packageUnit: (m['package_unit'] ?? 'adet') as String,
        barcode: (m['barcode'] ?? '') as String,
        notes: (m['notes'] ?? '') as String,
        origin: (m['origin'] ?? 'bilinmiyor') as String,
        manufacturer: (m['manufacturer'] ?? '') as String,
        isRegional: ((m['is_regional'] ?? 0) as num) == 1,
        province: (m['province'] ?? '') as String,
        ingredientsText: (m['ingredients_text'] ?? '') as String,
        ingredientsConfirmed: ((m['ingredients_confirmed'] ?? 0) as num) == 1,
      );
}
