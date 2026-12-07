import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../shared/models/order.dart';
import '../../shared/money.dart';
import '../../shared/services/auth.dart';
import '../../shared/services/repo.dart';
import '../../shared/services/paystack.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/net_image.dart';

class OrdersScreen extends ConsumerWidget {
  final bool inTab;
  final VoidCallback? onShop;
  const OrdersScreen({super.key, this.inTab = false, this.onShop});
  static const steps = [OrderStatus.newOrder, OrderStatus.pickedUp, OrderStatus.outForDelivery, OrderStatus.deliveredPaid];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = auth.currentUser?.uid;
    return Scaffold(
      appBar: AppBar(automaticallyImplyLeading: !inTab, title: const Text('My orders'), actions: [
        TextButton.icon(onPressed: () => context.push('/staff-login'), icon: const Icon(Icons.badge_outlined, size: 18),
            label: const Text('Staff')),
      ]),
      body: uid == null ? const SizedBox() : StreamBuilder<List<ShopOrder>>(
        stream: ref.watch(repoProvider).myOrders(uid),
        builder: (_, s) {
          if (!s.hasData) return const Center(child: CircularProgressIndicator());
          final orders = s.data!;
          if (orders.isEmpty) {
            return EmptyState(icon: Icons.receipt_long_outlined, title: 'No orders yet',
                message: 'When you order, you can follow it here until it reaches you.',
                actionLabel: 'Start shopping', onAction: onShop ?? () => context.go('/'));
          }
          return ListView.separated(
            padding: const EdgeInsets.all(12),
            itemCount: orders.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (_, i) => _OrderTile(o: orders[i]),
          );
        },
      ),
    );
  }
}

class _OrderTile extends StatelessWidget {
  final ShopOrder o;
  const _OrderTile({required this.o});
  @override
  Widget build(BuildContext context) {
    final cancelled = o.status == OrderStatus.cancelled;
    final d = o.createdAt;
    return Card(child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Order ${o.ref}', style: const TextStyle(fontWeight: FontWeight.w800)),
            if (d != null) Text('${d.day}/${d.month}/${d.year}', style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
          ])),
          Text(naira(o.total), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          for (final it in o.items.take(4)) Padding(padding: const EdgeInsets.only(right: 6),
              child: ClipRRect(borderRadius: BorderRadius.circular(8), child: NetImage(it.image, width: 44, height: 44))),
          const SizedBox(width: 4),
          Expanded(child: Text(o.items.map((e) => '${e.qty}× ${e.name}').join(', '), maxLines: 2, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13))),
        ]),
        const SizedBox(height: 12),
        if (o.paidOnline)
          const Padding(padding: EdgeInsets.only(bottom: 8),
              child: Text('✓ Paid online', style: TextStyle(color: AppColors.success, fontWeight: FontWeight.w700)))
        else if (o.paymentMethod == 'paystack' && !cancelled && o.status != OrderStatus.deliveredPaid)
          OutlinedButton.icon(icon: const Icon(Icons.credit_card), label: const Text('Pay now with Paystack'),
              onPressed: () => payWithPaystack(o.id)),
        if (cancelled)
          const Text('Cancelled', style: TextStyle(color: AppColors.danger, fontWeight: FontWeight.w700))
        else
          Row(children: [
            for (var k = 0; k < OrdersScreen.steps.length; k++) ...[
              Expanded(child: Column(children: [
                Row(children: [
                  Expanded(child: Container(height: 3, color: k == 0 ? Colors.transparent
                      : (OrdersScreen.steps[k].index <= o.status.index ? AppColors.orange : AppColors.line))),
                  Icon(OrdersScreen.steps[k].index <= o.status.index ? Icons.check_circle : Icons.radio_button_unchecked,
                      color: OrdersScreen.steps[k].index <= o.status.index ? AppColors.orange : AppColors.line, size: 22),
                  Expanded(child: Container(height: 3, color: k == OrdersScreen.steps.length - 1 ? Colors.transparent
                      : (OrdersScreen.steps[k + 1].index <= o.status.index ? AppColors.orange : AppColors.line))),
                ]),
                const SizedBox(height: 4),
                Text(OrdersScreen.steps[k] == OrderStatus.deliveredPaid ? 'Delivered' : OrdersScreen.steps[k].label,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 10.5, fontWeight: OrdersScreen.steps[k] == o.status ? FontWeight.w800 : FontWeight.w500,
                        color: OrdersScreen.steps[k].index <= o.status.index ? AppColors.ink : AppColors.muted)),
              ])),
            ],
          ]),
      ]),
    ));
  }
}
