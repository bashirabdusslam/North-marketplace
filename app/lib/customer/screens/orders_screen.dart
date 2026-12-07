import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../shared/models/order.dart';
import '../../shared/money.dart';
import '../../shared/services/auth.dart';
import '../../shared/services/repo.dart';
import '../../shared/services/paystack.dart';

class OrdersScreen extends ConsumerWidget {
  const OrdersScreen({super.key});
  static const steps = [OrderStatus.newOrder, OrderStatus.pickedUp, OrderStatus.outForDelivery, OrderStatus.deliveredPaid];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = auth.currentUser?.uid;
    return Scaffold(
      appBar: AppBar(title: const Text('My orders'), actions: [
        TextButton(onPressed: () => context.push('/staff-login'), child: const Text('Staff')),
      ]),
      body: uid == null ? const SizedBox() : StreamBuilder<List<ShopOrder>>(
        stream: ref.watch(repoProvider).myOrders(uid),
        builder: (_, s) {
          final orders = s.data ?? [];
          if (orders.isEmpty) return const Center(child: Text('No orders yet'));
          return ListView(padding: const EdgeInsets.all(12), children: orders.map((o) => Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Order #${o.ref} · ${naira(o.total)}', style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(o.items.map((e) => '${e.qty}× ${e.name}').join(', '), maxLines: 2),
                const SizedBox(height: 6),
                if (o.paidOnline)
                  const Chip(avatar: Icon(Icons.verified, color: Colors.green, size: 18), label: Text('Paid online'))
                else if (o.paymentMethod == 'paystack' && o.status != OrderStatus.cancelled && o.status != OrderStatus.deliveredPaid)
                  OutlinedButton.icon(icon: const Icon(Icons.credit_card), label: const Text('Pay now with Paystack'),
                      onPressed: () => payWithPaystack(o.id)),
                const SizedBox(height: 10),
                if (o.status == OrderStatus.cancelled)
                  const Text('Cancelled', style: TextStyle(color: Colors.red))
                else
                  Row(children: [
                    for (final st in steps) Expanded(child: Column(children: [
                      Icon(st.index <= o.status.index ? Icons.check_circle : Icons.radio_button_unchecked,
                          color: st.index <= o.status.index ? Theme.of(context).colorScheme.primary : Colors.grey, size: 20),
                      Text(st.label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 10)),
                    ])),
                  ]),
              ]),
            ),
          )).toList());
        },
      ),
    );
  }
}
