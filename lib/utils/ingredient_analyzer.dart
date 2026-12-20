import 'text_normalize.dart';

/// Kural tablosunun sürümü. Kural değiştiğinde artırılır; eski analiz sonuçları
/// bu sürüm numarasıyla ayırt edilir.
const int kIngredientRulesVersion = 1;

class IngredientRule {
  const IngredientRule({
    required this.code,
    required this.label,
    required this.keywords,
    this.eCodes = const [],
    required this.source,
  });

  /// Kural kodu; veritabanında ve sonuç listesinde bu kodla tutulur.
  final String code;
  final String label;

  /// Katalog metninde aranacak ifadeler (Türkçe harfler indirgenmiş hâlde).
  final List<String> keywords;

  /// Bu kuralın kapsadığı E kodları, örn. 'E621'.
  final List<String> eCodes;

  /// Kuralın nereden geldiği. Doğrulanmamış kaynak açıkça yazılır.
  final String source;
}

class IngredientHit {
  const IngredientHit({required this.ruleCode, required this.label, required this.matchedText});
  final String ruleCode;
  final String label;
  final String matchedText;
}

class IngredientAnalysis {
  const IngredientAnalysis({
    required this.analyzed,
    required this.hits,
    required this.unknownENumbers,
    required this.rulesVersion,
  });

  /// false ise içindekiler metni hiç girilmemiştir; sonuç "temiz" anlamına gelmez.
  final bool analyzed;
  final List<IngredientHit> hits;

  /// Metinde geçen ama kural tablosunda karşılığı olmayan E kodları.
  final List<String> unknownENumbers;
  final int rulesVersion;

  int get cautionCount => hits.length;
}

/// Varsayılan kural kümesi. Kullanıcı talebiyle eklenen kurallar resmî mevzuat
/// metni açılıp doğrulanana kadar "doğrulanmadı" olarak işaretlidir.
const List<IngredientRule> kIngredientRules = [
  IngredientRule(
    code: 'PALMIYE_YAGI',
    label: 'Palmiye yağı',
    keywords: ['palmiye yagi', 'palm yagi'],
    source: 'Varsayılan küme (kullanıcı talebi). Resmî kaynak doğrulaması bekliyor.',
  ),
  IngredientRule(
    code: 'GLIKOZ_FRUKTOZ',
    label: 'Glikoz-früktoz şurubu',
    keywords: ['glikoz-fruktoz', 'glikoz fruktoz', 'glukoz-fruktoz', 'glukoz fruktoz', 'izoglikoz', 'izoglukoz'],
    source: 'Varsayılan küme (kullanıcı talebi). Resmî kaynak doğrulaması bekliyor.',
  ),
  IngredientRule(
    code: 'AROMA',
    label: 'Aroma verici',
    keywords: ['aroma verici', 'aroma'],
    source: 'Varsayılan küme (kullanıcı talebi). Resmî kaynak doğrulaması bekliyor.',
  ),
];

final RegExp _eNumberPattern = RegExp(r'(^|[^a-z0-9])e\s?(\d{3,4})([a-z]?)(?![a-z0-9])');

/// İçindekiler metnini kurallara göre çözümler. Sağlık, güvenlik ya da
/// "zararsız" hükmü üretmez; yalnızca hangi kuralın hangi ifadeyle eşleştiğini söyler.
IngredientAnalysis analyzeIngredients(
  String text, {
  List<IngredientRule> rules = kIngredientRules,
}) {
  final folded = foldTr(text);
  if (folded.isEmpty) {
    return const IngredientAnalysis(
      analyzed: false,
      hits: [],
      unknownENumbers: [],
      rulesVersion: kIngredientRulesVersion,
    );
  }

  final hits = <IngredientHit>[];
  final knownECodes = <String>{};
  for (final rule in rules) {
    knownECodes.addAll(rule.eCodes);
    for (final keyword in rule.keywords) {
      final pattern = RegExp(r'(^|[^a-z0-9])' + RegExp.escape(keyword) + r'($|[^a-z0-9])');
      if (pattern.hasMatch(folded)) {
        hits.add(IngredientHit(ruleCode: rule.code, label: rule.label, matchedText: keyword));
        break; // Aynı kural metinde birden fazla kez sayılmaz.
      }
    }
  }

  final detected = <String>{};
  for (final match in _eNumberPattern.allMatches(folded)) {
    detected.add('E${match.group(2)}${(match.group(3) ?? '').toUpperCase()}');
  }
  final unknown = detected.difference(knownECodes).toList()..sort();

  return IngredientAnalysis(
    analyzed: true,
    hits: hits,
    unknownENumbers: unknown,
    rulesVersion: kIngredientRulesVersion,
  );
}
