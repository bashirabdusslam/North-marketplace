import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:math';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/category.dart';
import '../models/order.dart';
import '../models/product.dart';
import '../models/store_settings.dart';

final db = FirebaseFirestore.instance;

/// All Firestore reads/writes go through here so screens stay simple.
class Repo {
  // ----- catalog -----
  Stream<List<Category>> categories() => db.collection('categories')
      .where('hidden', isEqualTo: false).orderBy('order').snapshots()
      .map((s) => s.docs.map(Category.fromDoc).toList());

  Stream<List<Product>> featured() => db.collection('products')
      .where('hidden', isEqualTo: false).where('featured', isEqualTo: true)
      .orderBy('createdAt', descending: true).limit(20).snapshots()
      .map((s) => s.docs.map(Product.fromDoc).toList());

  Stream<List<Product>> newArrivals() => db.collection('products')
      .where('hidden', isEqualTo: false).orderBy('createdAt', descending: true).limit(20).snapshots()
      .map((s) => s.docs.map(Product.fromDoc).toList());

  Stream<List<Product>> byCategory(String categoryId) => db.collection('products')
      .where('hidden', isEqualTo: false).where('categoryId', isEqualTo: categoryId)
      .orderBy('createdAt', descending: true).snapshots()
      .map((s) => s.docs.map(Product.fromDoc).toList());

  Future<List<Product>> search(String q) async {
    final term = q.trim().toLowerCase().split(' ').first;
    if (term.length < 2) return [];
    final s = await db.collection('products').where('hidden', isEqualTo: false)
        .where('searchKeywords', arrayContains: term).limit(40).get();
    return s.docs.map(Product.fromDoc).toList();
  }

  Stream<Product> product(String id) => db.doc('products/$id').snapshots().map(Product.fromDoc);

  Stream<StoreSettings> settings() =>
      db.doc('settings/store').snapshots().map((d) => StoreSettings.fromMap(d.data()));

  Stream<List<Map<String, dynamic>>> banners() => db.collection('promotions')
      .where('type', isEqualTo: 'banner').where('active', isEqualTo: true).orderBy('order').snapshots()
      .map((s) => s.docs.map((d) => {'id': d.id, ...d.data()}).toList());

  // ----- orders -----
  static String newOrderCode() {
    final n = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    return 'NM-${two(n.year % 100)}${two(n.month)}${two(n.day)}-${1000 + Random().nextInt(9000)}';
  }

  Future<String> placeOrder(ShopOrder o) async => (await db.collection('orders').add(o.toCreateMap())).id;

  Stream<List<ShopOrder>> myOrders(String uid) => db.collection('orders')
      .where('customerId', isEqualTo: uid).orderBy('createdAt', descending: true).snapshots()
      .map((s) => s.docs.map(ShopOrder.fromDoc).toList());

  Stream<List<ShopOrder>> riderOrders(String uid) => db.collection('orders')
      .where('riderId', isEqualTo: uid).orderBy('createdAt', descending: true).limit(50).snapshots()
      .map((s) => s.docs.map(ShopOrder.fromDoc).where((o) => o.status != OrderStatus.cancelled).toList());

  Stream<List<ShopOrder>> ordersByStatus(OrderStatus st) => db.collection('orders')
      .where('status', isEqualTo: st.key).orderBy('createdAt', descending: true).limit(100).snapshots()
      .map((s) => s.docs.map(ShopOrder.fromDoc).toList());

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

  // ----- admin -----
  Future<void> saveProduct(Product p, ProductPrivate priv) async {
    final ref = p.id.isEmpty ? db.collection('products').doc() : db.doc('products/${p.id}');
    final batch = db.batch();
    batch.set(ref, {...p.toMap(), if (p.id.isEmpty) 'createdAt': FieldValue.serverTimestamp()}, SetOptions(merge: true));
    batch.set(db.doc('productPrivate/${ref.id}'), priv.toMap(p.price), SetOptions(merge: true));
    await batch.commit();
  }

  Stream<Map<String, dynamic>> dashboard() =>
      db.doc('stats/dashboard').snapshots().map((d) => d.data() ?? {});

  /// Dashboard numbers worked out in the admin browser (Spark mode, no Functions).
  Future<Map<String, dynamic>> dashboardLive() async {
    Future<int> count(Query q) async => (await q.count().get()).count ?? 0;
    final products = await count(db.collection('products'));
    final suppliers = await count(db.collection('suppliers'));
    final orders = await count(db.collection('orders'));
    final costs = {for (final d in (await db.collection('productPrivate').get()).docs) d.id: (d.data()['costPrice'] ?? 0) as int};
    int profitOf(ShopOrder o) => o.items.fold(0, (s, it) => s + (it.price - (costs[it.productId] ?? it.price)) * it.qty);
    var expected = 0, collected = 0;
    final open = await db.collection('orders').where('status', whereIn: ['new', 'picked_up', 'out_for_delivery']).get();
    for (final d in open.docs) { expected += profitOf(ShopOrder.fromDoc(d)); }
    final done = await db.collection('orders').where('status', isEqualTo: 'delivered_paid').get();
    for (final d in done.docs) { collected += profitOf(ShopOrder.fromDoc(d)); }
    return {'productCount': products, 'supplierCount': suppliers, 'orderCount': orders,
        'expectedProfit': expected, 'profitCollected': collected};
  }

  /// One tap in Admin › Settings fills starter categories + delivery fees (replaces seed.js on Spark).
  Future<void> seedStarterData() async {
    const cats = [
      ['sewing', 'Sewing Materials', 'content_cut'], ['ankara', 'Ankara', 'checkroom'],
      ['lace', 'Lace', 'auto_awesome'], ['shadda', 'Shadda', 'checkroom'],
      ['thread', 'Thread, Zips & Buttons', 'linear_scale'], ['kitchen', 'Kitchen & Home', 'kitchen'],
      ['pots', 'Pots', 'soup_kitchen'], ['blenders', 'Blenders', 'blender'],
      ['plates', 'Plates & Cups', 'restaurant'], ['flasks', 'Flasks & Coolers', 'local_drink'],
    ];
    final b = db.batch();
    for (var i = 0; i < cats.length; i++) {
      b.set(db.doc('categories/${cats[i][0]}'), {'name': cats[i][1], 'iconName': cats[i][2], 'order': i, 'hidden': false});
    }
    b.set(db.doc('settings/store'), {
      'storeName': 'North Marketplace', 'payOnDelivery': true, 'currency': 'NGN',
      'deliveryFees': {'Nassarawa': 1000, 'Fagge': 1000, 'Gwale': 1000, 'Dala': 1000, 'Tarauni': 1200, 'Kumbotso': 1500, 'Ungogo': 1500},
    }, SetOptions(merge: true));
    await b.commit();
  }
}

final repoProvider = Provider((_) => Repo());

/// For widgets that are not Riverpod consumers.
class RepoAccess { static final repo = Repo(); }
