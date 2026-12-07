import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/models/order.dart';
import '../../shared/models/product.dart';
import '../../shared/money.dart';
import '../../shared/services/repo.dart';

/// Kanban: New → Picked up → Out for delivery → Delivered & paid
class OrdersBoardPage extends ConsumerWidget {
  const OrdersBoardPage({super.key});
  static const cols = [OrderStatus.newOrder, OrderStatus.pickedUp, OrderStatus.outForDelivery, OrderStatus.deliveredPaid];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(repoProvider);
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final st in cols) Expanded(child: Container(
        margin: const EdgeInsets.all(8),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(color: const Color(0xFFF7F7F8), borderRadius: BorderRadius.circular(12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(st.label, style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Expanded(child: StreamBuilder<List<ShopOrder>>(
            stream: repo.ordersByStatus(st),
            builder: (_, s) => ListView(children: (s.data ?? []).map((o) => Card(child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('#${o.ref} · ${naira(o.total)}', style: const TextStyle(fontWeight: FontWeight.w700)),
                Text('${o.customerName} · ${o.phone}'),
                Text('${o.area} · ${o.items.length} item(s)', style: const TextStyle(color: Colors.grey)),
                Text(o.paidOnline ? 'Paid online (Paystack)' : 'Pay on delivery: ${o.paymentMethod}',
                    style: TextStyle(color: o.paidOnline ? Colors.green : Colors.orange.shade800)),
                Text(o.riderName == null ? 'No rider' : 'Rider: ${o.riderName}'),
                if (st == OrderStatus.newOrder) _PriceCheck(o),
                Row(children: [
                  TextButton(onPressed: () => _assign(context, repo, o), child: const Text('Assign rider')),
                  if (st == OrderStatus.newOrder || st == OrderStatus.pickedUp)
                    IconButton(tooltip: 'Cancel order', icon: const Icon(Icons.close, color: Colors.red),
                        onPressed: () => repo.cancelOrder(o)),
                  if (st.next != null)
                    FilledButton.tonal(onPressed: () => repo.setStatus(o.id, st.next!), child: const Text('Next →')),
                ]),
              ]),
            ))).toList()),
          )),
        ]),
      )),
    ]);
  }

  Future<void> _assign(BuildContext context, Repo repo, ShopOrder o) async {
    final riders = await FirebaseFirestore.instance.collection('staff')
        .where('role', isEqualTo: 'rider').where('active', isEqualTo: true).get();
    if (!context.mounted) return;
    showDialog(context: context, builder: (_) => SimpleDialog(title: const Text('Assign rider'), children: [
      for (final r in riders.docs) SimpleDialogOption(
        child: Text(r.data()['name'] ?? r.id),
        onPressed: () { repo.assignRider(o.id, r.id, r.data()['name'] ?? ''); Navigator.pop(context); }),
    ]));
  }
}

/// Spark mode has no server price check, so the board compares order prices with current prices.
class _PriceCheck extends StatelessWidget {
  final ShopOrder o;
  const _PriceCheck(this.o);
  @override
  Widget build(BuildContext context) => FutureBuilder<List<String>>(
        future: () async {
          final bad = <String>[];
          for (final it in o.items) {
            final d = await FirebaseFirestore.instance.doc('products/${it.productId}').get();
            final cur = d.exists ? Product.fromDoc(d).currentPrice : null;
            if (cur != it.price) bad.add('${it.name}: ordered ${naira(it.price)}, now ${cur == null ? 'deleted' : naira(cur)}');
          }
          return bad;
        }(),
        builder: (_, s) => s.data == null ? const SizedBox.shrink() : s.data!.isEmpty
            ? const Text('✓ Prices OK', style: TextStyle(color: Colors.green))
            : Text('⚠ ${s.data!.join('; ')}', style: const TextStyle(color: Colors.red)),
      );
}
