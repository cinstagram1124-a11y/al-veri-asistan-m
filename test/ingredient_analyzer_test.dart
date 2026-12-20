import 'package:flutter_test/flutter_test.dart';
import 'package:ev_asistanim/utils/ingredient_analyzer.dart';
import 'package:ev_asistanim/utils/text_normalize.dart';

void main() {
  group('Türkçe metin normalizasyonu', () {
    test('büyük harf ve aksanlar aynı anahtara döner', () {
      expect(foldTr('ŞEKER'), 'seker');
      expect(foldTr('İçindekiler'), 'icindekiler');
      expect(foldTr('Früktoz'), 'fruktoz');
    });

    test('Türkçe I harfi ı olarak küçültülür', () {
      expect(trLower('I'), 'ı');
    });
  });

  group('içerik analizi', () {
    test('boş metin analiz edilmemiş sayılır ve temiz denmez', () {
      final result = analyzeIngredients('   ');
      expect(result.analyzed, isFalse);
      expect(result.hits, isEmpty);
    });

    test('palmiye yağı ve aroma verici yakalanır', () {
      final result = analyzeIngredients('Un, Palmiye Yağı, Tuz, Aroma verici');
      expect(result.hits.map((h) => h.ruleCode), containsAll(['PALMIYE_YAGI', 'AROMA']));
      expect(result.cautionCount, 2);
    });

    test('glikoz-früktoz şurubu Türkçe harflerle yakalanır', () {
      final result = analyzeIngredients('Şeker, Glikoz-Früktoz Şurubu');
      expect(result.hits.single.ruleCode, 'GLIKOZ_FRUKTOZ');
    });

    test('aroma kelimesi kelime sınırına göre eşleşir', () {
      final result = analyzeIngredients('aromatik bitki özü');
      expect(result.hits.where((h) => h.ruleCode == 'AROMA'), isEmpty);
    });

    test('aynı kural birden fazla kez sayılmaz', () {
      final result = analyzeIngredients('palmiye yağı, palmiye yağı, palm yağı');
      expect(result.hits.length, 1);
    });

    test('tanınmayan E kodları ayrı listelenir ve hit sayılmaz', () {
      final result = analyzeIngredients('Su, E621, e 330');
      expect(result.hits, isEmpty);
      expect(result.unknownENumbers, ['E330', 'E621']);
    });
  });
}
