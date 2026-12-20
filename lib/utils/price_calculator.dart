import 'text_normalize.dart';

/// Bir fiyat gözleminin güncel sayılacağı gün sayısı. 30 gün ve daha eski
/// gözlemler "eski" işaretlenir ve karşılaştırmada kullanılmaz.
const int kPriceFreshnessDays = 30;

/// TL metnini kuruş cinsinden tamsayıya dönüştürür.
/// Kayan noktalı para hesabı yapmaz; en fazla iki ondalık basamağı kabul eder.
int parseTryToMinorUnits(String input) {
  final value = input.trim().replaceAll(',', '.');
  final match = RegExp(r'^(\d+)(?:\.(\d{1,2}))?$').firstMatch(value);
  if (match == null) {
    throw const FormatException('Fiyatı en fazla iki ondalık basamakla gir.');
  }
  final major = int.parse(match.group(1)!);
  final fraction = (match.group(2) ?? '').padRight(2, '0');
  final minor = major * 100 + (fraction.isEmpty ? 0 : int.parse(fraction));
  if (minor < 0) throw const FormatException('Fiyat negatif olamaz.');
  return minor;
}

double? calculateUnitPriceTry({
  required int amountMinor,
  required double? packageAmount,
}) {
  if (amountMinor < 0 || packageAmount == null ||
      !packageAmount.isFinite || packageAmount <= 0) {
    return null;
  }
  return (amountMinor / 100) / packageAmount;
}

/// Ekranda gösterilecek birim fiyat. [value] TL cinsindendir; [label] birimin adıdır.
class DisplayUnitPrice {
  const DisplayUnitPrice(this.value, this.label);
  final double value;
  final String label;

  String format() => '${value.toStringAsFixed(2).replaceAll('.', ',')} TL/$label';
}

/// Ambalaj birimini taban birime çevirerek TL/kg, TL/l ya da TL/adet hesaplar.
/// g ve ml girişleri kg ve l karşılığına ölçeklenir. Tanınmayan birim null döner.
DisplayUnitPrice? calculateDisplayUnitPrice({
  required int amountMinor,
  required double? packageAmount,
  required String packageUnit,
}) {
  if (amountMinor < 0 || packageAmount == null ||
      !packageAmount.isFinite || packageAmount <= 0) {
    return null;
  }
  final tl = amountMinor / 100;
  switch (foldTr(packageUnit)) {
    case 'kg':
      return DisplayUnitPrice(tl / packageAmount, 'kg');
    case 'g':
      return DisplayUnitPrice(tl / packageAmount * 1000, 'kg');
    case 'l':
      return DisplayUnitPrice(tl / packageAmount, 'l');
    case 'ml':
      return DisplayUnitPrice(tl / packageAmount * 1000, 'l');
    case 'adet':
      return DisplayUnitPrice(tl / packageAmount, 'adet');
    default:
      return null;
  }
}

/// Gözlem tarihi, [now] gününe göre [kPriceFreshnessDays] günden kısaysa true.
/// Gün farkı yerel takvim gününe göre alınır; gelecek tarihli gözlem güncel sayılmaz.
bool isFreshObservation(String observedAtIso, DateTime now) {
  final observed = DateTime.tryParse(observedAtIso);
  if (observed == null) return false;
  final local = observed.toLocal();
  final today = now.toLocal();
  final observedDay = DateTime.utc(local.year, local.month, local.day);
  final todayDay = DateTime.utc(today.year, today.month, today.day);
  final days = todayDay.difference(observedDay).inDays;
  return days >= 0 && days < kPriceFreshnessDays;
}
