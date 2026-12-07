import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/order.dart';
import '../models/product.dart';

class CartNotifier extends Notifier<Map<String, OrderItem>> {
  @override
  Map<String, OrderItem> build() => {};

  void add(Product p, {int qty = 1}) {
    final cur = state[p.id];
    state = {...state, p.id: OrderItem(productId: p.id, name: p.name,
        image: p.images.isEmpty ? '' : p.images.first, price: p.currentPrice, qty: (cur?.qty ?? 0) + qty)};
  }

  void setQty(String id, int qty) {
    final cur = state[id];
    if (cur == null) return;
    if (qty <= 0) { state = {...state}..remove(id); return; }
    state = {...state, id: OrderItem(productId: id, name: cur.name, image: cur.image, price: cur.price, qty: qty)};
  }

  void clear() => state = {};
  int get subtotal => state.values.fold(0, (s, e) => s + e.lineTotal);
  int get count => state.values.fold(0, (s, e) => s + e.qty);
}

final cartProvider = NotifierProvider<CartNotifier, Map<String, OrderItem>>(CartNotifier.new);
