import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../shared/money.dart';
import '../../shared/services/cart.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/net_image.dart';

class CartScreen extends ConsumerWidget {
  final bool inTab;
  final VoidCallback? onShop;
  const CartScreen({super.key, this.inTab = false, this.onShop});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(cartProvider);
    final items = cart.values.toList();
    final subtotal = items.fold<int>(0, (s, e) => s + e.lineTotal);
    final count = items.fold<int>(0, (s, e) => s + e.qty);
    final n = ref.read(cartProvider.notifier);
    return Scaffold(
      appBar: AppBar(automaticallyImplyLeading: !inTab, title: Text(items.isEmpty ? 'Cart' : 'Cart ($count)'), actions: [
        if (items.isNotEmpty) TextButton(onPressed: n.clear, child: const Text('Clear')),
      ]),
      body: items.isEmpty
          ? EmptyState(icon: Icons.shopping_bag_outlined, title: 'Your cart is empty',
              message: 'Find something you like and add it here.', actionLabel: 'Start shopping',
              onAction: onShop ?? () => context.go('/'))
          : ListView.separated(
              padding: const EdgeInsets.all(12),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (_, i) {
                final it = items[i];
                return Card(child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Row(children: [
                    GestureDetector(
                      onTap: () => context.push('/p/${it.productId}'),
                      child: ClipRRect(borderRadius: BorderRadius.circular(10), child: NetImage(it.image, width: 76, height: 76))),
                    const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(it.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 4),
                      Text(naira(it.price), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                      const SizedBox(height: 6),
                      Row(children: [
                        _btn(it.qty == 1 ? Icons.delete_outline : Icons.remove, () => n.setQty(it.productId, it.qty - 1)),
                        SizedBox(width: 34, child: Text('${it.qty}', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800))),
                        _btn(Icons.add, () => n.setQty(it.productId, it.qty + 1)),
                        const Spacer(),
                        if (it.qty > 1) Text(naira(it.lineTotal), style: const TextStyle(color: AppColors.muted)),
                      ]),
                    ])),
                  ]),
                ));
              }),
      bottomNavigationBar: items.isEmpty ? null : Container(
        decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: AppColors.line))),
        child: SafeArea(child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Row(children: [
            Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Subtotal', style: TextStyle(color: AppColors.muted, fontSize: 12.5)),
              Text(naira(subtotal), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 19)),
            ]),
            const SizedBox(width: 16),
            Expanded(child: FilledButton(onPressed: () => context.push('/checkout'), child: const Text('Checkout'))),
          ]),
        )),
      ),
    );
  }

  Widget _btn(IconData i, VoidCallback f) => InkWell(
        onTap: f, borderRadius: BorderRadius.circular(8),
        child: Container(width: 32, height: 32,
            decoration: BoxDecoration(border: Border.all(color: AppColors.line), borderRadius: BorderRadius.circular(8)),
            child: Icon(i, size: 18)),
      );
}
