import 'package:flutter_test/flutter_test.dart';
import 'package:ev_asistanim/utils/price_calculator.dart';

void main() {
  group('taban birim fiyatı', () {
    test('kg için TL/kg hesaplanır', () {
      final unit = calculateDisplayUnitPrice(
          amountMinor: 10000, packageAmount: 2, packageUnit: 'kg');
      expect(unit!.label, 'kg');
      expect(unit.value, closeTo(50, 0.0001));
      expect(unit.format(), '50,00 TL/kg');
    });

    test('g girişi kg karşılığına ölçeklenir', () {
      final unit = calculateDisplayUnitPrice(
          amountMinor: 10000, packageAmount: 500, packageUnit: 'g');
      expect(unit!.label, 'kg');
      expect(unit.value, closeTo(200, 0.0001));
    });

    test('ml ve büyük harfli birim l karşılığına ölçeklenir', () {
      final unit = calculateDisplayUnitPrice(
          amountMinor: 3000, packageAmount: 750, packageUnit: 'ML');
      expect(unit!.label, 'l');
      expect(unit.value, closeTo(40, 0.0001));
    });

    test('adet için TL/adet hesaplanır', () {
      final unit = calculateDisplayUnitPrice(
          amountMinor: 4500, packageAmount: 3, packageUnit: 'adet');
      expect(unit!.label, 'adet');
      expect(unit.format(), '15,00 TL/adet');
    });

    test('tanınmayan birim ve geçersiz değerler null döner', () {
      expect(calculateDisplayUnitPrice(
          amountMinor: 100, packageAmount: 1, packageUnit: 'paket'), isNull);
      expect(calculateDisplayUnitPrice(
          amountMinor: 100, packageAmount: null, packageUnit: 'kg'), isNull);
      expect(calculateDisplayUnitPrice(
          amountMinor: 100, packageAmount: 0, packageUnit: 'kg'), isNull);
      expect(calculateDisplayUnitPrice(
          amountMinor: -1, packageAmount: 1, packageUnit: 'kg'), isNull);
    });
  });

  group('30 gün kuralı', () {
    final now = DateTime(2026, 12, 20, 12);

    test('29 gün önceki gözlem güncel', () {
      final observed = DateTime(2026, 11, 21, 12).toIso8601String();
      expect(isFreshObservation(observed, now), isTrue);
    });

    test('30 gün önceki gözlem eski', () {
      final observed = DateTime(2026, 11, 20, 12).toIso8601String();
      expect(isFreshObservation(observed, now), isFalse);
    });

    test('31 gün önceki gözlem eski', () {
      final observed = DateTime(2026, 11, 19, 12).toIso8601String();
      expect(isFreshObservation(observed, now), isFalse);
    });

    test('geçersiz tarih eski sayılır', () {
      expect(isFreshObservation('bozuk', now), isFalse);
    });

    test('gelecek tarihli gözlem güncel sayılmaz', () {
      final observed = DateTime(2026, 12, 21, 12).toIso8601String();
      expect(isFreshObservation(observed, now), isFalse);
    });
  });
}
