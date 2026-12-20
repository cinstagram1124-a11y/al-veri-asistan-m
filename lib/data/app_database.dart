import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/product.dart';
import '../utils/ingredient_analyzer.dart';
import '../utils/text_normalize.dart';

class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  /// Şema sürümü. Yedek geri yükleme bu sürümden yeni dosyaları reddeder.
  static const int schemaVersion = 4;

  Future<Database>? _opening;

  /// Açma işlemi tek bir Future olarak tutulur; eşzamanlı çağrılar aynı
  /// veritabanı bağlantısını bekler ve ikinci bağlantı açılmaz.
  Future<Database> get db async {
    final existing = _opening;
    if (existing != null) return existing;
    final created = _open();
    _opening = created;
    try {
      return await created;
    } catch (_) {
      _opening = null;
      rethrow;
    }
  }

  void invalidateHandle() {
    _opening = null;
  }

  Future<Database> _open() async {
    final root = await getDatabasesPath();
    return openDatabase(
      p.join(root, 'ev_asistanim.db'),
      version: schemaVersion,
      onConfigure: (database) async {
        await database.execute('PRAGMA foreign_keys = ON');
        await database.execute('PRAGMA busy_timeout = 5000');
      },
      onCreate: (database, version) async {
        await database.execute('''CREATE TABLE products(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          name TEXT NOT NULL CHECK(length(trim(name)) > 0),
          brand TEXT NOT NULL DEFAULT '', category TEXT NOT NULL,
          variant TEXT NOT NULL DEFAULT '', package_amount REAL,
          package_unit TEXT NOT NULL DEFAULT 'adet', barcode TEXT NOT NULL DEFAULT '',
          notes TEXT NOT NULL DEFAULT '', created_at TEXT NOT NULL,
          origin TEXT NOT NULL DEFAULT 'bilinmiyor',
          manufacturer TEXT NOT NULL DEFAULT '',
          is_regional INTEGER NOT NULL DEFAULT 0,
          province TEXT NOT NULL DEFAULT '',
          ingredients_text TEXT NOT NULL DEFAULT '',
          ingredients_confirmed INTEGER NOT NULL DEFAULT 0)''');
        await database.execute('''CREATE TABLE lists(
          id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL CHECK(length(trim(name)) > 0),
          created_at TEXT NOT NULL)''');
        await database.execute('''CREATE TABLE list_items(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          list_id INTEGER NOT NULL REFERENCES lists(id) ON DELETE CASCADE,
          product_id INTEGER REFERENCES products(id) ON DELETE SET NULL,
          title TEXT NOT NULL CHECK(length(trim(title)) > 0),
          quantity REAL NOT NULL CHECK(quantity > 0), unit TEXT NOT NULL DEFAULT 'adet',
          status TEXT NOT NULL DEFAULT 'bekliyor' CHECK(status IN ('bekliyor','sepette','alındı','vazgeçildi')),
          notes TEXT NOT NULL DEFAULT '')''');
        // Stok tabloları v4'te kullanılmaz; eski verinin ve eski yedeklerin
        // bütünlüğü için yerinde bırakılır.
        await database.execute('''CREATE TABLE stock_batches(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          product_id INTEGER NOT NULL REFERENCES products(id) ON DELETE RESTRICT,
          quantity REAL NOT NULL CHECK(quantity >= 0), unit TEXT NOT NULL,
          purchase_date TEXT, expiry_date TEXT, expiry_type TEXT NOT NULL DEFAULT 'belirtilmemiş',
          lot TEXT NOT NULL DEFAULT '',
          location TEXT NOT NULL DEFAULT '', notes TEXT NOT NULL DEFAULT '',
          seller TEXT NOT NULL DEFAULT '', actual_price_minor INTEGER)''');
        await database.execute('''CREATE TABLE stock_movements(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          batch_id INTEGER NOT NULL REFERENCES stock_batches(id) ON DELETE CASCADE,
          kind TEXT NOT NULL, quantity REAL NOT NULL CHECK(quantity > 0),
          created_at TEXT NOT NULL, notes TEXT NOT NULL DEFAULT '')''');
        await database.execute('''CREATE TABLE price_observations(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          product_id INTEGER NOT NULL REFERENCES products(id) ON DELETE CASCADE,
          seller TEXT NOT NULL, amount_minor INTEGER NOT NULL CHECK(amount_minor >= 0),
          currency TEXT NOT NULL DEFAULT 'TRY', package_amount REAL, package_unit TEXT,
          source_type TEXT NOT NULL, source_url TEXT NOT NULL DEFAULT '',
          observed_at TEXT NOT NULL, notes TEXT NOT NULL DEFAULT '')''');
        await _createIngredientHits(database);
        await _createIndexes(database);
      },
      onUpgrade: (database, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await database.execute("ALTER TABLE stock_batches ADD COLUMN seller TEXT NOT NULL DEFAULT ''");
          await database.execute('ALTER TABLE stock_batches ADD COLUMN actual_price_minor INTEGER');
          await database.execute("CREATE INDEX IF NOT EXISTS idx_items_list_status ON list_items(list_id, status)");
        }
        if (oldVersion < 3) {
          await database.execute("ALTER TABLE stock_batches ADD COLUMN expiry_type TEXT NOT NULL DEFAULT 'belirtilmemiş'");
        }
        if (oldVersion < 4) {
          await database.execute("ALTER TABLE products ADD COLUMN origin TEXT NOT NULL DEFAULT 'bilinmiyor'");
          await database.execute("ALTER TABLE products ADD COLUMN manufacturer TEXT NOT NULL DEFAULT ''");
          await database.execute('ALTER TABLE products ADD COLUMN is_regional INTEGER NOT NULL DEFAULT 0');
          await database.execute("ALTER TABLE products ADD COLUMN province TEXT NOT NULL DEFAULT ''");
          await database.execute("ALTER TABLE products ADD COLUMN ingredients_text TEXT NOT NULL DEFAULT ''");
          await database.execute('ALTER TABLE products ADD COLUMN ingredients_confirmed INTEGER NOT NULL DEFAULT 0');
          await _createIngredientHits(database);
        }
      },
    );
  }

  Future<void> _createIngredientHits(DatabaseExecutor database) async {
    await database.execute('''CREATE TABLE IF NOT EXISTS ingredient_hits(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          product_id INTEGER NOT NULL REFERENCES products(id) ON DELETE CASCADE,
          rule_code TEXT NOT NULL, rule_version INTEGER NOT NULL,
          matched_text TEXT NOT NULL, analyzed_at TEXT NOT NULL)''');
  }

  Future<void> _createIndexes(DatabaseExecutor database) async {
    await database.execute('CREATE INDEX IF NOT EXISTS idx_products_barcode ON products(barcode)');
    await database.execute('CREATE INDEX IF NOT EXISTS idx_items_list ON list_items(list_id, status)');
    await database.execute('CREATE INDEX IF NOT EXISTS idx_prices_product_date ON price_observations(product_id, observed_at)');
    await database.execute('CREATE INDEX IF NOT EXISTS idx_hits_product ON ingredient_hits(product_id)');
  }

  /// Ürünleri Türkçe karakterlere duyarsız arar. SQLite LIKE yalnızca ASCII harfleri
  /// büyük/küçük yapar, bu yüzden eşleştirme Dart tarafında yapılır.
  Future<List<Product>> products({String query = ''}) async {
    final database = await db;
    final rows = await database.query('products');
    final all = rows.map(Product.fromMap).toList()
      ..sort((a, b) => foldTr(a.name).compareTo(foldTr(b.name)));
    final key = foldTr(query);
    if (key.isEmpty) return all;
    return all.where((product) => [
      product.name, product.brand, product.barcode, product.manufacturer,
    ].any((field) => foldTr(field).contains(key))).toList();
  }

  Future<Product?> productByBarcode(String code) async {
    final trimmed = code.trim();
    if (trimmed.isEmpty) return null;
    final rows = await (await db).query('products',
        where: 'barcode = ?', whereArgs: [trimmed], limit: 1);
    return rows.isEmpty ? null : Product.fromMap(rows.first);
  }

  Future<int> saveProduct(Product product) async {
    final name = product.name.trim();
    if (name.isEmpty) throw ArgumentError('Ürün adı boş olamaz.');
    if (product.packageAmount != null &&
        (!product.packageAmount!.isFinite || product.packageAmount! <= 0)) {
      throw ArgumentError('Ambalaj miktarı pozitif ve geçerli olmalıdır.');
    }
    if (product.packageUnit.trim().isEmpty) {
      throw ArgumentError('Ambalaj birimi boş olamaz.');
    }
    if (!kOriginValues.contains(product.origin)) {
      throw ArgumentError('Menşe yerli, ithal ya da bilinmiyor olmalıdır.');
    }
    final database = await db;
    final values = product.toMap()..remove('id');
    if (product.id == null) {
      values['created_at'] = DateTime.now().toUtc().toIso8601String();
      return database.insert('products', values);
    }
    await database.update('products', values, where: 'id = ?', whereArgs: [product.id]);
    return product.id!;
  }

  Future<bool> deleteProduct(int id) async {
    final database = await db;
    return database.transaction((txn) async {
      // Eski stok kayıtları ve fiyat geçmişi olan ürün veri kaybını önlemek için silinmez.
      final history = Sqflite.firstIntValue(await txn.rawQuery(
        '''SELECT
          (SELECT COUNT(*) FROM stock_batches WHERE product_id = ?) +
          (SELECT COUNT(*) FROM price_observations WHERE product_id = ?)''',
        [id, id],
      )) ?? 0;
      if (history > 0) return false;
      final deleted = await txn.delete('products', where: 'id = ?', whereArgs: [id]);
      return deleted == 1;
    });
  }

  /// Ürünün içerik analizi sonucunu saklar. Eski sonuçlar silinip yenisi yazılır.
  Future<void> replaceIngredientHits(int productId, IngredientAnalysis analysis) async {
    final database = await db;
    final now = DateTime.now().toUtc().toIso8601String();
    await database.transaction((txn) async {
      await txn.delete('ingredient_hits', where: 'product_id = ?', whereArgs: [productId]);
      for (final hit in analysis.hits) {
        await txn.insert('ingredient_hits', {
          'product_id': productId,
          'rule_code': hit.ruleCode,
          'rule_version': analysis.rulesVersion,
          'matched_text': hit.matchedText,
          'analyzed_at': now,
        });
      }
    });
  }

  Future<int> createList(String name) async {
    if (name.trim().isEmpty) throw ArgumentError('Liste adı boş olamaz.');
    return (await db).insert('lists', {
      'name': name.trim(), 'created_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  Future<List<Map<String, Object?>>> lists() async =>
      (await db).query('lists', orderBy: 'id DESC');

  Future<void> addListItem(int listId, String title, double quantity, String unit) async {
    if (title.trim().isEmpty || !quantity.isFinite || quantity <= 0 || unit.trim().isEmpty) {
      throw ArgumentError('Ürün adı, pozitif miktar ve birim girilmelidir.');
    }
    await (await db).insert('list_items', {
      'list_id': listId, 'title': title.trim(), 'quantity': quantity, 'unit': unit.trim(),
    });
  }

  Future<List<Map<String, Object?>>> listItems(int listId) async =>
      (await db).query('list_items', where: 'list_id = ?', whereArgs: [listId], orderBy: 'id DESC');

  Future<void> setItemStatus(int id, String status) async {
    const allowed = {'bekliyor', 'sepette', 'vazgeçildi'};
    if (!allowed.contains(status)) {
      throw ArgumentError('Geçersiz liste durumu.');
    }
    final database = await db;
    final rows = await database.query('list_items', columns: ['status'],
        where: 'id = ?', whereArgs: [id], limit: 1);
    if (rows.isEmpty) throw StateError('Liste kalemi bulunamadı.');
    if (rows.first['status'] == 'alındı') {
      throw StateError('Satın alınmış kalemin durumu değiştirilemez.');
    }
    await database.update('list_items', {'status': status}, where: 'id = ?', whereArgs: [id]);
  }

  Future<void> deleteListItem(int id) async =>
      (await db).delete('list_items', where: 'id = ?', whereArgs: [id]);

  /// Satın alınan liste kalemini kapatır. Fiyat girildiyse fiyat gözlemi, ürünün
  /// kendi ambalaj bilgisiyle kaydedilir; liste kalemindeki miktar kullanılmaz.
  /// Stok takibi v4'te yoktur.
  Future<void> recordPurchase(
    int listItemId,
    int productId, {
    String seller = '',
    int? amountMinor,
  }) async {
    if (amountMinor != null && amountMinor < 0) {
      throw ArgumentError('Ödenen fiyat negatif olamaz.');
    }
    final database = await db;
    await database.transaction((txn) async {
      final items = await txn.query('list_items', where: 'id = ?', whereArgs: [listItemId], limit: 1);
      if (items.isEmpty) throw StateError('Alışveriş kalemi bulunamadı.');
      final item = items.first;
      if (item['status'] == 'alındı') throw StateError('Bu kalem daha önce satın alınmış.');
      if (item['status'] == 'vazgeçildi') {
        throw StateError('Vazgeçilmiş kalem satın alma olarak kaydedilemez.');
      }
      final products = await txn.query('products',
          columns: ['package_amount', 'package_unit'], where: 'id = ?', whereArgs: [productId], limit: 1);
      if (products.isEmpty) throw StateError('Seçilen ürün bulunamadı.');
      final product = products.first;
      final now = DateTime.now().toUtc().toIso8601String();
      if (amountMinor != null) {
        await txn.insert('price_observations', {
          'product_id': productId,
          'seller': seller.trim().isEmpty ? 'Satıcı belirtilmedi' : seller.trim(),
          'amount_minor': amountMinor,
          'currency': 'TRY',
          'package_amount': product['package_amount'],
          'package_unit': product['package_unit'],
          'source_type': 'fiilî satın alma',
          'source_url': '',
          'observed_at': now,
          'notes': 'Alışveriş listesi kalemi #$listItemId üzerinden kaydedildi.',
        });
      }
      await txn.update('list_items', {'status': 'alındı', 'product_id': productId},
          where: 'id = ?', whereArgs: [listItemId]);
    });
  }

  Future<int> addPriceObservation(
    int productId, {
    required String seller,
    required int amountMinor,
    double? packageAmount,
    String? packageUnit,
    required String sourceType,
    String sourceUrl = '',
    String notes = '',
  }) async {
    if (seller.trim().isEmpty) throw ArgumentError('Satıcı adı boş olamaz.');
    if (amountMinor < 0) throw ArgumentError('Fiyat negatif olamaz.');
    if (packageAmount != null && (!packageAmount.isFinite || packageAmount <= 0)) {
      throw ArgumentError('Ambalaj miktarı pozitif olmalıdır.');
    }
    if (packageAmount != null && (packageUnit == null || packageUnit.trim().isEmpty)) {
      throw ArgumentError('Ambalaj birimi boş olamaz.');
    }
    if (sourceType.trim().isEmpty) throw ArgumentError('Fiyat kaynağı belirtilmelidir.');
    final url = sourceUrl.trim();
    if (url.isNotEmpty) {
      final parsed = Uri.tryParse(url);
      if (parsed == null || !{'http', 'https'}.contains(parsed.scheme) || parsed.host.isEmpty) {
        throw ArgumentError('Kaynak bağlantısı geçerli bir HTTP(S) adresi olmalıdır.');
      }
    }
    return (await db).insert('price_observations', {
      'product_id': productId,
      'seller': seller.trim(),
      'amount_minor': amountMinor,
      'currency': 'TRY',
      'package_amount': packageAmount,
      'package_unit': packageUnit?.trim(),
      'source_type': sourceType.trim(),
      'source_url': url,
      'observed_at': DateTime.now().toUtc().toIso8601String(),
      'notes': notes.trim(),
    });
  }

  Future<List<Map<String, Object?>>> priceObservations(int productId) async =>
      (await db).query('price_observations', where: 'product_id = ?',
          whereArgs: [productId], orderBy: 'observed_at DESC, id DESC');
}
