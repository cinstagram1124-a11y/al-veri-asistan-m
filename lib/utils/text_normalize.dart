/// Türkçe büyük/küçük harf dönüşümü. Dart'ın toLowerCase() işlemi 'I' harfini
/// Türkçe kurala göre 'ı' yapmaz; bu yüzden harfler önce elle dönüştürülür.
String trLower(String input) =>
    input.replaceAll('I', 'ı').replaceAll('İ', 'i').toLowerCase();

const _foldMap = <String, String>{
  'ı': 'i',
  'ğ': 'g',
  'ü': 'u',
  'ş': 's',
  'ö': 'o',
  'ç': 'c',
  'â': 'a',
  'î': 'i',
  'û': 'u',
};

/// Arama ve eşleştirme için Türkçe harfleri ASCII karşılıklarına indirger.
/// "Şeker" ve "seker" aynı anahtara döner.
String foldTr(String input) {
  final buffer = StringBuffer();
  for (final ch in trLower(input).split('')) {
    buffer.write(_foldMap[ch] ?? ch);
  }
  return buffer.toString().trim();
}
