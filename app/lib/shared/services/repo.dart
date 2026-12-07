import 'dart:convert';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/category.dart';
import '../models/order.dart';
import '../models/product.dart';
import '../models/promotion.dart';
import '../models/store_settings.dart';
import '../money.dart';

final db = FirebaseFirestore.instance;

int _newestFirst(DateTime? a, DateTime? b) =>
    (b ?? DateTime(2100)).compareTo(a ?? DateTime(2100)); // just-written docs (no server time yet) go first

/// All Firestore reads/writes go through here so screens stay simple.
/// Queries use only equality filters and sort on the phone, so they work
/// even before composite indexes are deployed.
class Repo {
  // ----- catalog -----
  Stream<List<Category>> categories() => db.collection('categories')
      .where('hidden', isEqualTo: false).snapshots()
      .map((s) => s.docs.map(Category.fromDoc).toList()..sort((a, b) => a.order.compareTo(b.order)));

  Stream<List<Category>> allCategories() => db.collection('categories').snapshots()
      .map((s) => s.docs.map(Category.fromDoc).toList()..sort((a, b) => a.order.compareTo(b.order)));

  Stream<List<Product>> _visible() => db.collection('products').where('hidden', isEqualTo: false).snapshots()
      .map((s) => s.docs.map(Product.fromDoc).toList()..sort((a, b) => _newestFirst(a.createdAt, b.createdAt)));

  Stream<List<Product>> featured() => _visible().map((l) => l.where((p) => p.featured).take(20).toList());

  Stream<List<Product>> newArrivals() => _visible().map((l) => l.take(20).toList());

  Stream<List<Product>> byCategory(String categoryId) => db.collection('products')
      .where('hidden', isEqualTo: false).where('categoryId', isEqualTo: categoryId).snapshots()
      .map((s) => s.docs.map(Product.fromDoc).toList()..sort((a, b) => _newestFirst(a.createdAt, b.createdAt)));

  Future<List<Product>> search(String q) async {
    final words = q.trim().toLowerCase().split(RegExp(r'\s+')).where((w) => w.length >= 2).toList();
    if (words.isEmpty) return [];
    final s = await db.collection('products').where('hidden', isEqualTo: false)
        .where('searchKeywords', arrayContains: words.first).limit(60).get();
    final all = s.docs.map(Product.fromDoc).toList();
    // Extra words narrow the result on the phone.
    return all.where((p) => words.every((w) => p.name.toLowerCase().contains(w))).toList();
  }

  Stream<Product> product(String id) => db.doc('products/$id').snapshots().map(Product.fromDoc);

  Stream<StoreSettings> settings() =>
      db.doc('settings/store').snapshots().map((d) => StoreSettings.fromMap(d.data()));

  Stream<List<Promotion>> banners() => db.collection('promotions').snapshots().map((s) => s.docs
      .map(Promotion.fromDoc).where((p) => p.active && p.imageUrl.isNotEmpty).toList()
    ..sort((a, b) => a.order.compareTo(b.order)));

  // ----- orders -----
  static String newOrderCode() {
    final n = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    return 'NM-${two(n.year % 100)}${two(n.month)}${two(n.day)}-${1000 + Random().nextInt(9000)}';
  }

  Future<String> placeOrder(ShopOrder o) async => (await db.collection('orders').add(o.toCreateMap())).id;

  Stream<List<ShopOrder>> myOrders(String uid) => db.collection('orders')
      .where('customerId', isEqualTo: uid).snapshots()
      .map((s) => s.docs.map(ShopOrder.fromDoc).toList()..sort((a, b) => _newestFirst(a.createdAt, b.createdAt)));

  Stream<List<ShopOrder>> riderOrders(String uid) => db.collection('orders')
      .where('riderId', isEqualTo: uid).snapshots()
      .map((s) => s.docs.map(ShopOrder.fromDoc).where((o) => o.status != OrderStatus.cancelled).toList()
        ..sort((a, b) => _newestFirst(a.createdAt, b.createdAt)));

  Stream<List<ShopOrder>> ordersByStatus(OrderStatus st) => db.collection('orders')
      .where('status', isEqualTo: st.key).snapshots()
      .map((s) => s.docs.map(ShopOrder.fromDoc).toList()..sort((a, b) => _newestFirst(a.createdAt, b.createdAt)));

  /// Every order (admin/manager). Fine for a young shop; add paging later.
  Stream<List<ShopOrder>> allOrders() => db.collection('orders').snapshots()
      .map((s) => s.docs.map(ShopOrder.fromDoc).toList()..sort((a, b) => _newestFirst(a.createdAt, b.createdAt)));

  Future<void> setStatus(String orderId, OrderStatus st) => db.doc('orders/$orderId').update({
        'status': st.key,
        'updatedAt': FieldValue.serverTimestamp(),
        'statusHistory': FieldValue.arrayUnion([{'status': st.key, 'at': Timestamp.now()}]),
      });

  /// Assigning a rider confirms the order: stock is taken off once (Spark mode has no Functions).
  Future<void> assignRider(String orderId, String riderId, String riderName) =>
      db.runTransaction((t) async {
        final ref = db.doc('orders/$orderId');
        final o = ShopOrder.fromDoc(await t.get(ref));
        if (!o.stockApplied) {
          for (final it in o.items) {
            t.update(db.doc('products/${it.productId}'), {'stock': FieldValue.increment(-it.qty)});
          }
        }
        t.update(ref, {'riderId': riderId, 'riderName': riderName, 'stockApplied': true});
      });

  /// Admin cancels: puts stock back if it was taken.
  Future<void> cancelOrder(ShopOrder o) async {
    final b = db.batch();
    if (o.stockApplied) {
      for (final it in o.items) {
        b.update(db.doc('products/${it.productId}'), {'stock': FieldValue.increment(it.qty)});
      }
    }
    b.update(db.doc('orders/${o.id}'), {
      'status': 'cancelled', 'stockApplied': false, 'updatedAt': FieldValue.serverTimestamp(),
      'statusHistory': FieldValue.arrayUnion([{'status': 'cancelled', 'at': Timestamp.now()}]),
    });
    await b.commit();
  }

  // ----- admin: products -----
  Stream<List<Product>> allProducts() => db.collection('products').snapshots()
      .map((s) => s.docs.map(Product.fromDoc).toList()..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())));

  /// Admin only (rules). Map productId -> private data.
  Stream<Map<String, ProductPrivate>> allPrivate() => db.collection('productPrivate').snapshots()
      .map((s) => {for (final d in s.docs) d.id: ProductPrivate.fromMap(d.data())});

  Future<String> saveProduct(Product p, ProductPrivate? priv) async {
    final ref = p.id.isEmpty ? db.collection('products').doc() : db.doc('products/${p.id}');
    final batch = db.batch();
    batch.set(ref, {...p.toMap(), if (p.id.isEmpty) 'createdAt': FieldValue.serverTimestamp()}, SetOptions(merge: true));
    if (priv != null) batch.set(db.doc('productPrivate/${ref.id}'), priv.toMap(p.price), SetOptions(merge: true));
    await batch.commit();
    return ref.id;
  }

  Future<void> deleteProduct(String id) async {
    final b = db.batch();
    b.delete(db.doc('products/$id'));
    b.delete(db.doc('productPrivate/$id'));
    await b.commit();
  }

  // ----- admin: categories -----
  Future<void> saveCategory(Category c) async {
    if (c.id.isEmpty) {
      await db.collection('categories').add(c.toMap());
    } else {
      await db.doc('categories/${c.id}').set(c.toMap(), SetOptions(merge: true));
    }
  }

  Future<void> reorderCategories(List<Category> ordered) async {
    final b = db.batch();
    for (var i = 0; i < ordered.length; i++) {
      b.update(db.doc('categories/${ordered[i].id}'), {'order': i});
    }
    await b.commit();
  }

  Future<int> productCountIn(String categoryId) async =>
      (await db.collection('products').where('categoryId', isEqualTo: categoryId).count().get()).count ?? 0;

  // ----- admin: promotions -----
  Stream<List<Promotion>> allPromotions() => db.collection('promotions').snapshots().map((s) =>
      s.docs.map(Promotion.fromDoc).toList()..sort((a, b) => a.order.compareTo(b.order)));

  Future<void> savePromotion(Promotion p) async {
    if (p.id.isEmpty) {
      await db.collection('promotions').add({...p.toMap(), 'createdAt': FieldValue.serverTimestamp()});
    } else {
      await db.doc('promotions/${p.id}').set(p.toMap(), SetOptions(merge: true));
    }
  }

  // ----- dashboard -----
  Stream<Map<String, dynamic>> dashboard() =>
      db.doc('stats/dashboard').snapshots().map((d) => d.data() ?? {});

  /// Dashboard numbers worked out in the admin browser (Spark mode, no Functions).
  Future<Map<String, dynamic>> dashboardLive() async {
    final products = (await db.collection('products').get()).docs.map(Product.fromDoc).toList();
    final costs = {for (final d in (await db.collection('productPrivate').get()).docs) d.id: asInt(d.data()['costPrice'])};
    final orders = (await db.collection('orders').get()).docs.map(ShopOrder.fromDoc).toList();
    int profitOf(ShopOrder o) => o.items.fold(0, (s, it) => s + (it.price - (costs[it.productId] ?? it.price)) * it.qty);
    var expected = 0, collected = 0, sales = 0;
    final byStatus = <String, int>{for (final s in OrderStatus.values) s.key: 0};
    for (final o in orders) {
      byStatus[o.status.key] = (byStatus[o.status.key] ?? 0) + 1;
      if (o.status == OrderStatus.deliveredPaid) { collected += profitOf(o); sales += o.subtotal; }
      else if (o.status != OrderStatus.cancelled) { expected += profitOf(o); }
    }
    final suppliers = <String>{
      for (final d in (await db.collection('suppliers').get()).docs) (d.data()['shopName'] ?? d.id).toString().toLowerCase(),
    };
    final privDocs = (await db.collection('productPrivate').get()).docs;
    for (final d in privDocs) {
      final s = (d.data()['supplierShop'] ?? '').toString().trim().toLowerCase();
      if (s.isNotEmpty) suppliers.add(s);
    }
    return {
      'productCount': products.length,
      'lowStock': products.where((p) => p.stock <= 2).length,
      'hiddenCount': products.where((p) => p.hidden).length,
      'supplierCount': suppliers.length,
      'orderCount': orders.length,
      'byStatus': byStatus,
      'expectedProfit': expected,
      'profitCollected': collected,
      'salesCollected': sales,
      'recent': orders.take(5).toList(),
    };
  }

  // ----- setup -----
  /// One tap in Admin › Settings fills starter categories + delivery fees (replaces seed.js on Spark).
  /// Existing categories keep their name/order/hidden; only missing ones are added.
  Future<void> seedStarterData() async {
    const cats = [
      ['sewing', 'Sewing Materials', 'content_cut'], ['ankara', 'Ankara', 'checkroom'],
      ['lace', 'Lace', 'auto_awesome'], ['shadda', 'Shadda', 'checkroom'],
      ['thread', 'Thread, Zips & Buttons', 'linear_scale'], ['kitchen', 'Kitchen & Home', 'kitchen'],
      ['pots', 'Pots', 'soup_kitchen'], ['blenders', 'Blenders', 'blender'],
      ['plates', 'Plates & Cups', 'restaurant'], ['flasks', 'Flasks & Coolers', 'local_drink'],
    ];
    final existing = {for (final d in (await db.collection('categories').get()).docs) d.id};
    final b = db.batch();
    for (var i = 0; i < cats.length; i++) {
      if (existing.contains(cats[i][0])) continue;
      b.set(db.doc('categories/${cats[i][0]}'), {'name': cats[i][1], 'iconName': cats[i][2], 'order': i, 'hidden': false});
    }
    final st = await db.doc('settings/store').get();
    b.set(db.doc('settings/store'), {
      if (st.data()?['storeName'] == null) 'storeName': 'North Marketplace',
      'payOnDelivery': true, 'currency': 'NGN',
      if ((st.data()?['deliveryFees'] as Map?)?.isNotEmpty != true)
        'deliveryFees': {'Nassarawa': 1000, 'Fagge': 1000, 'Gwale': 1000, 'Dala': 1000, 'Tarauni': 1200, 'Kumbotso': 1500, 'Ungogo': 1500},
    }, SetOptions(merge: true));
    await b.commit();
  }

  /// Reads assets/starter_products.json and adds missing categories + products.
  /// Products whose name already exists (any case) are skipped.
  /// Item: {name, categoryName, description, price, stock, imageUrls, featured, costPrice?, supplierShop?, supplierPhone?, marketLocation?}
  Future<({int categories, int products, int skipped})> importStarterProducts() async {
    final raw = jsonDecode(await rootBundle.loadString('assets/starter_products.json'));
    final list = (raw is List ? raw : (raw is Map ? (raw['products'] as List? ?? []) : []))
        .whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    if (list.isEmpty) return (categories: 0, products: 0, skipped: 0);

    final cats = (await db.collection('categories').get()).docs.map(Category.fromDoc).toList();
    final catByName = {for (final c in cats) c.name.trim().toLowerCase(): c.id};
    var nextOrder = cats.isEmpty ? 0 : cats.map((c) => c.order).reduce((a, b) => a > b ? a : b) + 1;
    final names = {for (final d in (await db.collection('products').get()).docs) (d.data()['name'] ?? '').toString().trim().toLowerCase()};

    var newCats = 0, newProducts = 0, skipped = 0;
    WriteBatch b = db.batch();
    var ops = 0;
    Future<void> flush([bool force = false]) async {
      if (ops >= 400 || (force && ops > 0)) { await b.commit(); b = db.batch(); ops = 0; }
    }

    for (final m in list) {
      final name = (m['name'] ?? '').toString().trim();
      if (name.isEmpty || names.contains(name.toLowerCase())) { skipped++; continue; }
      final catName = (m['categoryName'] ?? m['category'] ?? 'Other').toString().trim();
      var catId = catByName[catName.toLowerCase()];
      if (catId == null) {
        final ref = db.collection('categories').doc();
        b.set(ref, Category(id: ref.id, name: catName, order: nextOrder++).toMap());
        catId = ref.id; catByName[catName.toLowerCase()] = catId; newCats++; ops++;
      }
      final images = [
        for (final u in (m['imageUrls'] as List? ?? m['images'] as List? ?? []))
          if (u.toString().trim().isNotEmpty) _absoluteUrl(u.toString().trim()),
      ];
      final p = Product(id: '', name: name, description: (m['description'] ?? '').toString(), categoryId: catId,
          price: asInt(m['price']), stock: asInt(m['stock']), images: images, featured: m['featured'] == true);
      final ref = db.collection('products').doc();
      b.set(ref, {...p.toMap(), 'createdAt': FieldValue.serverTimestamp()});
      ops++;
      if (m['costPrice'] != null || m['supplierShop'] != null) {
        b.set(db.doc('productPrivate/${ref.id}'), ProductPrivate(costPrice: asInt(m['costPrice']),
            supplierShop: (m['supplierShop'] ?? '').toString(), supplierPhone: (m['supplierPhone'] ?? '').toString(),
            marketLocation: (m['marketLocation'] ?? '').toString()).toMap(p.price));
        ops++;
      }
      names.add(name.toLowerCase()); newProducts++;
      await flush();
    }
    await flush(true);
    return (categories: newCats, products: newProducts, skipped: skipped);
  }

  /// 'products/x.jpg' or '/products/x.jpg' -> full https URL on the admin site, so phones can load it too.
  static String _absoluteUrl(String u) {
    if (u.startsWith('http://') || u.startsWith('https://')) return u;
    if (kIsWeb) return Uri.base.resolve(u.startsWith('/') ? u : '/$u').toString();
    return u;
  }
}

final repoProvider = Provider((_) => Repo());

/// For widgets that are not Riverpod consumers.
class RepoAccess { static final repo = Repo(); }
