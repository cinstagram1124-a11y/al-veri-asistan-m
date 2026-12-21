import 'package:flutter/material.dart';

import '../data/app_database.dart';
import '../models/product.dart';
import '../services/backup_service.dart';
import '../utils/ingredient_analyzer.dart';
import '../utils/price_calculator.dart';
import '../utils/text_normalize.dart';
import '../utils/user_message.dart';
import 'ocr_screen.dart';
import 'scanner_screen.dart';

/// Taban birimi hesaplanabilen ambalaj birimleri.
const List<String> kAllowedUnits = ['g', 'kg', 'ml', 'l', 'adet'];

const Map<String, String> kOriginLabels = {
  'yerli': 'Yerli',
  'ithal': 'İthal',
  'bilinmiyor': 'Menşe bilinmiyor',
};

void showMessage(BuildContext context, String text) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int tab = 0;
  String search = '';
  int refresh = 0;

  void changed() => setState(() => refresh++);

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      _ProductsPage(search: search, refresh: refresh, onChanged: changed),
      _ListsPage(refresh: refresh, onChanged: changed),
    ];
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ev Asistanım'),
        actions: [
          IconButton(
            tooltip: 'Şifreli yedek oluştur',
            onPressed: () => backup(context),
            icon: const Icon(Icons.backup_outlined),
          ),
          IconButton(
            tooltip: 'Yedekten geri yükle',
            onPressed: () => restore(context),
            icon: const Icon(Icons.restore),
          ),
          IconButton(
            tooltip: 'Barkod okut',
            onPressed: scan,
            icon: const Icon(Icons.qr_code_scanner),
          ),
          IconButton(
            tooltip: 'İçindekiler etiketini oku',
            onPressed: ocr,
            icon: const Icon(Icons.document_scanner_outlined),
          ),
        ],
      ),
      body: Column(
        children: [
          if (tab == 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Ürün, marka, üretici veya barkod ara',
                  border: OutlineInputBorder(),
                ),
                onChanged: (value) => setState(() => search = value),
              ),
            ),
          Expanded(child: pages[tab]),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          if (tab == 0) {
            await showProductDialog(context, onSaved: changed);
          } else {
            await createListDialog(context, changed);
          }
        },
        icon: const Icon(Icons.add),
        label: Text(tab == 0 ? 'Ürün ekle' : 'Liste ekle'),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (value) => setState(() => tab = value),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            selectedIcon: Icon(Icons.inventory_2),
            label: 'Ürünler',
          ),
          NavigationDestination(
            icon: Icon(Icons.shopping_cart_outlined),
            selectedIcon: Icon(Icons.shopping_cart),
            label: 'Listeler',
          ),
        ],
      ),
    );
  }

  /// Parola en az 12 karakter olmalı; hata nedeni diyalogda gösterilir.
  Future<String?> _askBackupPassword(BuildContext context, {required String title}) async {
    final isCreate = title.contains('oluştur');
    final controller = TextEditingController();
    final confirm = TextEditingController();
    var error = '';
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: controller,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Yedek parolası',
                  helperText: 'En az 12 karakter. Güvenli bir yerde sakla.',
                ),
              ),
              if (isCreate)
                TextField(
                  controller: confirm,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Parolayı tekrar gir'),
                ),
              if (error.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    error,
                    style: TextStyle(color: Theme.of(dialogContext).colorScheme.error),
                  ),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('İptal'),
            ),
            FilledButton(
              onPressed: () {
                if (controller.text.length < 12) {
                  setDialogState(() => error = 'Parola en az 12 karakter olmalı.');
                  return;
                }
                if (isCreate && controller.text != confirm.text) {
                  setDialogState(() => error = 'Parolalar eşleşmiyor.');
                  return;
                }
                Navigator.pop(dialogContext, controller.text);
              },
              child: const Text('Devam et'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    confirm.dispose();
    return result;
  }

  Future<void> backup(BuildContext context) async {
    final password = await _askBackupPassword(context, title: 'Şifreli yedek oluştur');
    if (password == null || !context.mounted) return;
    try {
      final path = await BackupService.instance.createBackup(password);
      if (context.mounted) showMessage(context, 'Şifreli yedek kaydedildi: $path');
    } catch (error) {
      if (context.mounted) showMessage(context, 'Yedek oluşturulamadı: ${userMessage(error)}');
    }
  }

  Future<void> restore(BuildContext context) async {
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Yedekten geri yükle'),
        content: const Text(
          'Geri yükleme mevcut uygulama verilerinin yerine yedekteki verileri koyar. '
          'Devam etmeden önce mevcut verilerin için ayrıca yedek aldığından emin ol.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('İptal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Devam et'),
          ),
        ],
      ),
    );
    if (accepted != true || !context.mounted) return;
    final password = await _askBackupPassword(context, title: 'Yedek parolasını gir');
    if (password == null || !context.mounted) return;
    try {
      final name = await BackupService.instance.restoreBackup(password);
      if (!context.mounted) return;
      setState(() => refresh++);
      showMessage(context, '$name geri yüklendi.');
    } catch (error) {
      if (context.mounted) showMessage(context, 'Geri yükleme başarısız: ${userMessage(error)}');
    }
  }

  /// Barkod önce mevcut ürünlerde aranır; eşleşme varsa çift kayıt açılmaz.
  Future<void> scan() async {
    final code = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const ScannerScreen()),
    );
    if (code == null || !mounted) return;
    try {
      final existing = await AppDatabase.instance.productByBarcode(code);
      if (!mounted) return;
      if (existing != null) {
        showMessage(context, 'Bu barkod zaten kayıtlı. Ürün kartı açıldı.');
        await showProductDialog(context, product: existing, onSaved: changed);
      } else {
        await showProductDialog(context, barcode: code, onSaved: changed);
      }
    } catch (error) {
      if (mounted) showMessage(context, 'Barkod işlenemedi: ${userMessage(error)}');
    }
  }

  /// OCR metni içindekiler alanına gider; kullanıcı onaylamadan analiz kaydedilmez.
  Future<void> ocr() async {
    final text = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const OcrScreen()),
    );
    if (text != null && mounted) {
      await showProductDialog(context, ingredients: text, onSaved: changed);
    }
  }
}

class _ProductsPage extends StatelessWidget {
  const _ProductsPage({required this.search, required this.refresh, required this.onChanged});

  final String search;
  final int refresh;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Product>>(
      key: ValueKey('$search-$refresh'),
      future: AppDatabase.instance.products(query: search),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _Empty(
            icon: Icons.error_outline,
            title: 'Ürünler yüklenemedi',
            detail: snapshot.error.toString(),
          );
        }
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final items = snapshot.data!;
        if (items.isEmpty) {
          return const _Empty(
            icon: Icons.inventory_2_outlined,
            title: 'Henüz ürün yok',
            detail: 'Ürünleri elle ekleyebilir veya barkod okutabilirsin.',
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
          itemCount: items.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (context, index) =>
              _ProductCard(product: items[index], onChanged: onChanged),
        );
      },
    );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({required this.product, required this.onChanged});

  final Product product;
  final VoidCallback onChanged;

  String get _subtitle {
    final ingredientState = product.ingredientsText.trim().isEmpty
        ? 'İçerik girilmedi'
        : product.ingredientsConfirmed
            ? 'İçerik onaylı'
            : 'İçerik onaysız';
    return [
      if (product.brand.isNotEmpty) product.brand,
      product.category,
      kOriginLabels[product.origin] ?? kOriginLabels['bilinmiyor']!,
      if (product.isRegional)
        product.province.isEmpty ? 'Yöresel' : 'Yöresel · ${product.province}',
      ingredientState,
      if (product.barcode.isNotEmpty) product.barcode,
    ].join(' · ');
  }

  Future<void> _handle(BuildContext context, String action) async {
    switch (action) {
      case 'edit':
        await showProductDialog(context, product: product, onSaved: onChanged);
      case 'analysis':
        await showAnalysisDialog(context, product);
      case 'price':
        await showPriceDialog(context, product, onSaved: onChanged);
      case 'prices':
        await showPriceHistory(context, product);
      case 'delete':
        await _delete(context);
    }
  }

  Future<void> _delete(BuildContext context) async {
    try {
      final deleted = await AppDatabase.instance.deleteProduct(product.id!);
      if (!context.mounted) return;
      if (deleted) {
        onChanged();
      } else {
        showMessage(context,
            'Bu ürünün fiyat veya eski stok geçmişi var. Veri kaybını önlemek için silinmedi.');
      }
    } catch (error) {
      if (context.mounted) showMessage(context, 'Ürün silinemedi: ${userMessage(error)}');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: const CircleAvatar(child: Icon(Icons.shopping_bag_outlined)),
        title: Text(product.name),
        subtitle: Text(_subtitle),
        trailing: PopupMenuButton<String>(
          onSelected: (action) => _handle(context, action),
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'edit', child: Text('Düzenle')),
            PopupMenuItem(value: 'analysis', child: Text('İçerik analizi')),
            PopupMenuItem(value: 'price', child: Text('Fiyat kaydet')),
            PopupMenuItem(value: 'prices', child: Text('Fiyat geçmişi')),
            PopupMenuItem(value: 'delete', child: Text('Sil')),
          ],
        ),
      ),
    );
  }
}

class _ListsPage extends StatelessWidget {
  const _ListsPage({required this.refresh, required this.onChanged});

  final int refresh;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, Object?>>>(
      key: ValueKey(refresh),
      future: AppDatabase.instance.lists(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final lists = snapshot.data!;
        if (lists.isEmpty) {
          return const _Empty(
            icon: Icons.checklist,
            title: 'Alışveriş listesi yok',
            detail: 'İhtiyaçlarını listelere ekleyerek takip et.',
          );
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
          children: lists.map((list) => Card(
            child: ListTile(
              leading: const Icon(Icons.list_alt),
              title: Text(list['name'] as String),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => _ListDetail(
                    id: list['id'] as int,
                    name: list['name'] as String,
                    onChanged: onChanged,
                  ),
                ),
              ),
            ),
          )).toList(),
        );
      },
    );
  }
}

class _ListDetail extends StatefulWidget {
  const _ListDetail({required this.id, required this.name, required this.onChanged});

  final int id;
  final String name;
  final VoidCallback onChanged;

  @override
  State<_ListDetail> createState() => _ListDetailState();
}

class _ListDetailState extends State<_ListDetail> {
  int tick = 0;

  Future<void> add() async {
    final title = TextEditingController();
    final qty = TextEditingController(text: '1');
    final unit = TextEditingController(text: 'adet');
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Liste kalemi'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: title, decoration: const InputDecoration(labelText: 'İhtiyaç / ürün')),
            TextField(
              controller: qty,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Miktar'),
            ),
            TextField(controller: unit, decoration: const InputDecoration(labelText: 'Birim')),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Ekle'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final amount = double.tryParse(qty.text.replaceAll(',', '.'));
    try {
      await AppDatabase.instance.addListItem(widget.id, title.text, amount ?? 0, unit.text);
      if (!mounted) return;
      setState(() => tick++);
      widget.onChanged();
    } catch (error) {
      if (mounted) showMessage(context, 'Kalem eklenemedi: ${userMessage(error)}');
    }
  }

  /// Satın alma: ürün seçilir, fiyat isteğe bağlıdır. Stok kaydı oluşturulmaz.
  Future<void> purchase(Map<String, Object?> item) async {
    final products = await AppDatabase.instance.products();
    if (!mounted) return;
    if (products.isEmpty) {
      showMessage(context, 'Satın almayı kaydetmek için önce ürün kataloğuna ürün ekle.');
      return;
    }
    final title = foldTr(item['title'] as String);
    Product? selected;
    for (final product in products) {
      if (foldTr(product.name) == title) {
        selected = product;
        break;
      }
    }
    // Onaylı ürünler önce gelir; onaysız ürün de seçilebilir ama işaretlenir.
    final confirmedFirst = [
      ...products.where((p) => p.ingredientsConfirmed),
      ...products.where((p) => !p.ingredientsConfirmed),
    ];
    final seller = TextEditingController();
    final price = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Satın alındı'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Liste miktarı: ${item['quantity']} ${item['unit']}'),
                DropdownButtonFormField<Product>(
                  value: selected,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Katalogdaki ürün'),
                  hint: const Text('Ürünü seç'),
                  items: confirmedFirst.map((p) => DropdownMenuItem(
                    value: p,
                    child: Text(
                      p.ingredientsConfirmed ? p.name : '${p.name} (içerik onaysız)',
                      overflow: TextOverflow.ellipsis,
                    ),
                  )).toList(),
                  onChanged: (value) => setDialogState(() => selected = value),
                ),
                TextField(controller: seller, decoration: const InputDecoration(labelText: 'Market / satıcı (isteğe bağlı)')),
                TextField(
                  controller: price,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Ödenen fiyat (TL, isteğe bağlı)'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('İptal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Kaydet'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    if (!mounted) return;
    final chosen = selected;
    if (chosen == null) {
      showMessage(context, 'Satın alınan ürünü katalogdan seçmelisin.');
      return;
    }
    int? priceMinor;
    if (price.text.trim().isNotEmpty) {
      try {
        priceMinor = parseTryToMinorUnits(price.text);
      } catch (error) {
        showMessage(context, userMessage(error));
        return;
      }
    }
    try {
      await AppDatabase.instance.recordPurchase(
        item['id'] as int,
        chosen.id!,
        seller: seller.text,
        amountMinor: priceMinor,
      );
      if (!mounted) return;
      setState(() => tick++);
      widget.onChanged();
      showMessage(context, 'Satın alma kaydedildi.');
    } catch (error) {
      if (mounted) showMessage(context, 'Satın alma kaydedilemedi: ${userMessage(error)}');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.name)),
        floatingActionButton: FloatingActionButton(onPressed: add, child: const Icon(Icons.add)),
        body: FutureBuilder<List<Map<String, Object?>>>(
          key: ValueKey(tick),
          future: AppDatabase.instance.listItems(widget.id),
          builder: (context, snapshot) {
            if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
            if (snapshot.data!.isEmpty) {
              return const Center(child: Text('Bu listede henüz kalem yok.'));
            }
            return ListView(
              padding: const EdgeInsets.only(bottom: 88),
              children: snapshot.data!.map((item) {
                final purchased = item['status'] == 'alındı';
                final title = item['title'] as String;
                return Card(
                  margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  child: ListTile(
                    leading: Icon(
                      purchased ? Icons.check_circle : Icons.shopping_basket_outlined,
                      color: purchased ? Colors.green : null,
                    ),
                    title: Text(
                      title,
                      style: TextStyle(decoration: purchased ? TextDecoration.lineThrough : null),
                    ),
                    subtitle: Text('${item['quantity']} ${item['unit']} · ${item['status']}'),
                    trailing: PopupMenuButton<String>(
                      enabled: !purchased,
                      onSelected: (action) async {
                        if (action == 'purchase') await purchase(item);
                        if (action == 'cart') {
                          await AppDatabase.instance.setItemStatus(item['id'] as int, 'sepette');
                          if (mounted) setState(() => tick++);
                        }
                        if (action == 'pending') {
                          await AppDatabase.instance.setItemStatus(item['id'] as int, 'bekliyor');
                          if (mounted) setState(() => tick++);
                        }
                        if (action == 'delete') {
                          await AppDatabase.instance.deleteListItem(item['id'] as int);
                          if (mounted) setState(() => tick++);
                          widget.onChanged();
                        }
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'cart', child: Text('Sepete al')),
                        PopupMenuItem(value: 'pending', child: Text('Bekliyor olarak işaretle')),
                        PopupMenuItem(value: 'purchase', child: Text('Satın alındı · fiyatı kaydet')),
                        PopupMenuItem(value: 'delete', child: Text('Listeden sil')),
                      ],
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
      );
}

/// Fiyat kaydı ürünün kendi ambalajına göre yazılır. Ambalaj bilgisi yoksa
/// birim fiyat hesaplanamayacağı için kayıt istenmez.
Future<void> showPriceDialog(BuildContext context, Product product, {required VoidCallback onSaved}) async {
  if (product.packageAmount == null || !kAllowedUnits.contains(foldTr(product.packageUnit))) {
    showMessage(context,
        'Fiyat kaydetmek için önce ürünün ambalaj miktarını ve birimini (g, kg, ml, l, adet) gir.');
    return;
  }
  final seller = TextEditingController();
  final price = TextEditingController();
  final url = TextEditingController();
  final notes = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text('${product.name} · Fiyat kaydı'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Ambalaj: ${product.packageAmount} ${product.packageUnit}'),
            TextField(controller: seller, decoration: const InputDecoration(labelText: 'Market / satıcı *')),
            TextField(
              controller: price,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Görülen fiyat (TL) *'),
            ),
            TextField(
              controller: url,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(labelText: 'Kaynak bağlantısı (isteğe bağlı)'),
            ),
            TextField(controller: notes, decoration: const InputDecoration(labelText: 'Not')),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('İptal'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('Kaydet'),
        ),
      ],
    ),
  );
  if (ok != true) return;
  try {
    final amountMinor = parseTryToMinorUnits(price.text);
    await AppDatabase.instance.addPriceObservation(
      product.id!,
      seller: seller.text,
      amountMinor: amountMinor,
      packageAmount: product.packageAmount,
      packageUnit: product.packageUnit,
      sourceType: url.text.trim().isEmpty ? 'manuel' : 'kullanıcı bağlantısı',
      sourceUrl: url.text,
      notes: notes.text,
    );
    onSaved();
  } catch (error) {
    if (context.mounted) showMessage(context, 'Fiyat kaydedilemedi: ${userMessage(error)}');
  }
}

String _formatDate(String iso) {
  final date = DateTime.tryParse(iso)?.toLocal();
  if (date == null) return iso;
  return '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';
}

DisplayUnitPrice? _unitPriceOf(Map<String, Object?> row) {
  return calculateDisplayUnitPrice(
    amountMinor: row['amount_minor'] as int,
    packageAmount: (row['package_amount'] as num?)?.toDouble(),
    packageUnit: (row['package_unit'] as String?) ?? '',
  );
}

/// Güncel gözlemler arasındaki en düşük birim fiyatı ve satıcısını döndürür.
String? _cheapestCurrent(List<Map<String, Object?>> rows, DateTime now) {
  DisplayUnitPrice? best;
  String? seller;
  for (final row in rows) {
    if (!isFreshObservation(row['observed_at'] as String, now)) continue;
    final unitPrice = _unitPriceOf(row);
    if (unitPrice == null) continue;
    if (best == null) {
      best = unitPrice;
      seller = row['seller'] as String;
    } else if (unitPrice.label == best.label && unitPrice.value < best.value) {
      best = unitPrice;
      seller = row['seller'] as String;
    }
  }
  if (best == null) return null;
  return '${best.format()} · $seller';
}

Future<void> showPriceHistory(BuildContext context, Product product) async {
  final rows = await AppDatabase.instance.priceObservations(product.id!);
  if (!context.mounted) return;
  final now = DateTime.now();
  final cheapest = _cheapestCurrent(rows, now);
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => SafeArea(
      child: SizedBox(
        height: MediaQuery.of(sheetContext).size.height * 0.65,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text('${product.name} · Fiyat geçmişi',
                  style: Theme.of(sheetContext).textTheme.titleMedium),
            ),
            if (cheapest != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Güncel en düşük: $cheapest'),
                ),
              ),
            const Divider(height: 1),
            Expanded(
              child: rows.isEmpty
                  ? const Center(child: Text('Henüz fiyat gözlemi yok.'))
                  : ListView.builder(
                      itemCount: rows.length,
                      itemBuilder: (context, index) {
                        final row = rows[index];
                        final observedAt = row['observed_at'] as String;
                        final fresh = isFreshObservation(observedAt, now);
                        final amountMinor = row['amount_minor'] as int;
                        final unitPrice = _unitPriceOf(row);
                        final url = row['source_url'] as String;
                        final notes = row['notes'] as String;
                        return ListTile(
                          leading: Icon(
                            fresh ? Icons.schedule : Icons.history,
                            color: fresh ? null : Colors.grey,
                          ),
                          title: Text(
                              '${(amountMinor / 100).toStringAsFixed(2).replaceAll('.', ',')} TL · ${row['seller']}'),
                          subtitle: Text([
                            '${_formatDate(observedAt)} · ${fresh ? 'güncel' : 'eski ($kPriceFreshnessDays+ gün)'} · ${row['source_type']}',
                            unitPrice == null
                                ? 'Birim fiyat: ambalaj bilgisi eksik'
                                : 'Birim fiyat: ${unitPrice.format()}',
                            if (url.isNotEmpty) 'Kaynak: $url',
                            if (notes.isNotEmpty) notes,
                          ].join('\n')),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// İçindekiler metnini kurallara göre çözer ve sonucu veritabanına yazar.
Future<void> showAnalysisDialog(BuildContext context, Product product) async {
  if (product.ingredientsText.trim().isEmpty) {
    showMessage(context, 'Bu ürünün içindekiler metni yok. Önce ürünü düzenleyip içindekileri gir.');
    return;
  }
  final analysis = analyzeIngredients(product.ingredientsText);
  try {
    await AppDatabase.instance.replaceIngredientHits(product.id!, analysis);
  } catch (error) {
    if (context.mounted) showMessage(context, 'Analiz kaydedilemedi: ${userMessage(error)}');
    return;
  }
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text('${product.name} · İçerik analizi'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: _analysisLines(analysis, product),
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Tamam'),
        ),
      ],
    ),
  );
}

List<Widget> _analysisLines(IngredientAnalysis analysis, Product product) {
  final lines = <Widget>[];
  if (!product.ingredientsConfirmed) {
    lines.add(const Padding(
      padding: EdgeInsets.only(bottom: 8),
      child: Text('Bu içindekiler metni henüz onaylanmadı. Sonuç ürünün gerçek içeriğiyle aynı olmayabilir.'),
    ));
  }
  lines.add(Text(
    analysis.cautionCount == 0
        ? 'Seçili kurallarda dikkat kalemi bulunmadı.'
        : '${analysis.cautionCount} dikkat kalemi bulundu.',
    style: const TextStyle(fontWeight: FontWeight.bold),
  ));
  for (final hit in analysis.hits) {
    lines.add(ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.warning_amber_rounded),
      title: Text(hit.label),
      subtitle: Text('Eşleşen ifade: ${hit.matchedText}'),
    ));
  }
  if (analysis.unknownENumbers.isNotEmpty) {
    lines.add(Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Text(
        'Kural tablosunda olmayan E kodları: ${analysis.unknownENumbers.join(', ')}. '
        'Bu kodlar değerlendirilmedi.',
      ),
    ));
  }
  lines.add(const Padding(
    padding: EdgeInsets.only(top: 12),
    child: Text(
      'Bu sonuç yalnızca girilen içindekiler metnine dayanır. Sağlık ya da güvenlik hükmü değildir.',
      style: TextStyle(fontSize: 12),
    ),
  ));
  return lines;
}

class _Empty extends StatelessWidget {
  const _Empty({required this.icon, required this.title, required this.detail});

  final IconData icon;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 52, color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 16),
              Text(title, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(detail, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium),
            ],
          ),
        ),
      );
}

Future<void> showProductDialog(
  BuildContext context, {
  Product? product,
  String barcode = '',
  String ingredients = '',
  required VoidCallback onSaved,
}) async {
  final name = TextEditingController(text: product?.name ?? '');
  final brand = TextEditingController(text: product?.brand ?? '');
  final manufacturer = TextEditingController(text: product?.manufacturer ?? '');
  final variant = TextEditingController(text: product?.variant ?? '');
  final code = TextEditingController(text: product?.barcode ?? barcode);
  final province = TextEditingController(text: product?.province ?? '');
  final ingredientsInput = TextEditingController(text: product?.ingredientsText ?? ingredients);
  final note = TextEditingController(text: product?.notes ?? '');
  final packageAmount = TextEditingController(text: product?.packageAmount?.toString() ?? '');
  final packageUnit = TextEditingController(text: product?.packageUnit ?? 'adet');
  String category = product?.category ?? 'Diğer';
  String origin = product?.origin ?? 'bilinmiyor';
  bool isRegional = product?.isRegional ?? false;
  bool confirmed = product?.ingredientsConfirmed ?? false;

  final ok = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setDialogState) => AlertDialog(
        title: Text(product == null ? 'Ürün ekle' : 'Ürünü düzenle'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Ürün adı *'),
              ),
              TextField(controller: brand, decoration: const InputDecoration(labelText: 'Marka')),
              TextField(
                controller: manufacturer,
                decoration: const InputDecoration(labelText: 'Üretici / ithalatçı (etiketten)'),
              ),
              DropdownButtonFormField<String>(
                value: category,
                decoration: const InputDecoration(labelText: 'Kategori'),
                items: const ['Gıda ve içecek', 'Temizlik', 'Kişisel bakım', 'Bebek ve çocuk',
                  'Ev ve mutfak', 'Elektronik', 'Giyim', 'Diğer']
                    .map((value) => DropdownMenuItem(value: value, child: Text(value)))
                    .toList(),
                onChanged: (value) => setDialogState(() => category = value ?? 'Diğer'),
              ),
              DropdownButtonFormField<String>(
                value: origin,
                decoration: const InputDecoration(labelText: 'Menşe (etiketten)'),
                items: kOriginValues
                    .map((value) => DropdownMenuItem(
                          value: value,
                          child: Text(kOriginLabels[value] ?? value),
                        ))
                    .toList(),
                onChanged: (value) => setDialogState(() => origin = value ?? 'bilinmiyor'),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Yöresel ürün'),
                value: isRegional,
                onChanged: (value) => setDialogState(() => isRegional = value),
              ),
              if (isRegional)
                TextField(
                  controller: province,
                  decoration: const InputDecoration(labelText: 'Üretim ili (isteğe bağlı)'),
                ),
              TextField(controller: variant, decoration: const InputDecoration(labelText: 'Varyant / model')),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: packageAmount,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Ambalaj miktarı'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: packageUnit,
                      decoration: const InputDecoration(
                        labelText: 'Birim',
                        helperText: 'g, kg, ml, l veya adet',
                      ),
                    ),
                  ),
                ],
              ),
              TextField(
                controller: code,
                keyboardType: TextInputType.text,
                decoration: const InputDecoration(labelText: 'Barkod'),
              ),
              TextField(
                controller: ingredientsInput,
                maxLines: 5,
                decoration: const InputDecoration(
                  labelText: 'İçindekiler',
                  helperText: 'Etiketteki metin. Fotoğraftan geldiyse düzelt.',
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('İçindekileri kontrol ettim'),
                subtitle: const Text('İçindekiler değiştiyse bu onayı yeniden işaretle.'),
                value: confirmed,
                onChanged: (value) => setDialogState(() => confirmed = value),
              ),
              TextField(
                controller: note,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Not'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Kaydet'),
          ),
        ],
      ),
    ),
  );
  if (ok != true) return;

  if (name.text.trim().isEmpty) {
    if (context.mounted) showMessage(context, 'Ürün adı boş olamaz.');
    return;
  }
  final rawAmount = packageAmount.text.trim();
  final amount = rawAmount.isEmpty ? null : double.tryParse(rawAmount.replaceAll(',', '.'));
  if (rawAmount.isNotEmpty && (amount == null || !amount.isFinite || amount <= 0)) {
    if (context.mounted) showMessage(context, 'Ambalaj miktarı pozitif bir sayı olmalı.');
    return;
  }
  final unit = foldTr(packageUnit.text);
  if (!kAllowedUnits.contains(unit)) {
    if (context.mounted) showMessage(context, 'Birim g, kg, ml, l veya adet olmalıdır.');
    return;
  }
  final ingredientsText = ingredientsInput.text.trim();
  try {
    final id = await AppDatabase.instance.saveProduct(Product(
      id: product?.id,
      name: name.text,
      brand: brand.text,
      category: category,
      variant: variant.text,
      packageAmount: amount,
      packageUnit: unit,
      barcode: code.text,
      notes: note.text,
      origin: origin,
      manufacturer: manufacturer.text,
      isRegional: isRegional,
      province: isRegional ? province.text : '',
      ingredientsText: ingredientsText,
      ingredientsConfirmed: confirmed && ingredientsText.isNotEmpty,
    ));
    // Boş metin de yazılır; böylece eski analiz sonuçları temizlenir.
    await AppDatabase.instance.replaceIngredientHits(id, analyzeIngredients(ingredientsText));
    onSaved();
  } catch (error) {
    if (context.mounted) showMessage(context, 'Ürün kaydedilemedi: ${userMessage(error)}');
  }
}

Future<void> createListDialog(BuildContext context, VoidCallback onChanged) async {
  final controller = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Yeni liste'),
      content: TextField(controller: controller, decoration: const InputDecoration(labelText: 'Liste adı')),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('İptal'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('Oluştur'),
        ),
      ],
    ),
  );
  if (ok == true && controller.text.trim().isNotEmpty) {
    await AppDatabase.instance.createList(controller.text);
    onChanged();
  }
}
