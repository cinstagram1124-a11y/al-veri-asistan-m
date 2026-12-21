import 'package:flutter_test/flutter_test.dart';
import 'package:ev_asistanim/models/product.dart';
import 'package:ev_asistanim/utils/price_calculator.dart';

void main() {
  test('Product round-trips its identifying and package fields', () {
    const product = Product(
      id: 7,
      name: 'Süt',
      brand: 'Örnek',
      category: 'Gıda ve içecek',
      variant: 'Tam yağlı',
      barcode: '8690000000000',
      packageAmount: 1000,
      packageUnit: 'ml',
    );
    final restored = Product.fromMap(product.toMap()..['id'] = 7);
    expect(restored.name, 'Süt');
    expect(restored.brand, 'Örnek');
    expect(restored.barcode, '8690000000000');
    expect(restored.packageAmount, 1000);
    expect(restored.packageUnit, 'ml');
  });

  group('TL price calculations', () {
    test('parses Turkish decimal separator without floating point rounding', () {
      expect(parseTryToMinorUnits('12,35'), 1235);
      expect(parseTryToMinorUnits('12.3'), 1230);
      expect(parseTryToMinorUnits('12'), 1200);
    });

    test('rejects negative or over-precision prices', () {
      expect(() => parseTryToMinorUnits('-1,00'), throwsFormatException);
      expect(() => parseTryToMinorUnits('1,234'), throwsFormatException);
      expect(() => parseTryToMinorUnits('abc'), throwsFormatException);
    });

    test('calculates unit price from minor currency units', () {
      expect(
        calculateUnitPriceTry(amountMinor: 1299, packageAmount: 1000),
        closeTo(0.01299, 0.0000001),
      );
      expect(calculateUnitPriceTry(amountMinor: 1299, packageAmount: 0), isNull);
    });
  });
}
