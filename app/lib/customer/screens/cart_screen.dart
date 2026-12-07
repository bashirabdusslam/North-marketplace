import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../shared/money.dart';
import '../../shared/services/cart.dart';

class CartScreen extends ConsumerWidget {
  const CartScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(cartProvider);
    final items = cart.values.toList();
    final subtotal = items.fold<int>(0, (s, e) => s + e.lineTotal);
    return Scaffold(
      appBar: AppBar(title: const Text('Cart')),
      body: items.isEmpty
          ? const Center(child: Text('Your cart is empty'))
          : ListView.separated(
              itemCount: items.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, i) {
                final it = items[i];
                return ListTile(
                  leading: it.image.isEmpty ? null : Image.network(it.image, width: 56, height: 56, fit: BoxFit.cover),
                  title: Text(it.name, maxLines: 2),
                  subtitle: Text(naira(it.price)),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(icon: const Icon(Icons.remove), onPressed: () => ref.read(cartProvider.notifier).setQty(it.productId, it.qty - 1)),
                    Text('${it.qty}'),
                    IconButton(icon: const Icon(Icons.add), onPressed: () => ref.read(cartProvider.notifier).setQty(it.productId, it.qty + 1)),
                  ]),
                );
              }),
      bottomNavigationBar: items.isEmpty ? null : SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton(onPressed: () => context.push('/checkout'),
              child: Text('Checkout · ${naira(subtotal)}')),
        ),
      ),
    );
  }
}
