import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../shared/models/order.dart';
import '../../shared/models/product.dart';
import '../../shared/money.dart';
import '../../shared/services/repo.dart';
import '../../shared/theme/app_theme.dart';
import '../widgets.dart';
import 'dashboard_page.dart' show DashboardColors;

/// Orders: New → Picked up → Out for delivery → Delivered & paid. Tabs on phones, columns on wide screens.
class OrdersBoardPage extends ConsumerStatefulWidget {
  const OrdersBoardPage({super.key});
  @override
  ConsumerState<OrdersBoardPage> createState() => _S();
}

class _S extends ConsumerState<OrdersBoardPage> {
  static const tabs = [OrderStatus.newOrder, OrderStatus.pickedUp, OrderStatus.outForDelivery, OrderStatus.deliveredPaid, OrderStatus.cancelled];
  String q = '';

  @override
  Widget build(BuildContext context) => StreamBuilder<List<ShopOrder>>(
        stream: ref.watch(repoProvider).allOrders(),
        builder: (_, s) {
          if (s.hasError) return Center(child: Text('Error: ${s.error}'));
          if (!s.hasData) return const Center(child: CircularProgressIndicator());
          final t = q.trim().toLowerCase();
          final all = s.data!.where((o) => t.isEmpty || '${o.ref} ${o.customerName} ${o.phone} ${o.area}'.toLowerCase().contains(t)).toList();
          List<ShopOrder> of(OrderStatus st) => all.where((o) => o.status == st).toList();
          final search = Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: TextField(decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search order, name, phone, area'),
                onChanged: (v) => setState(() => q = v)),
          );
          if (MediaQuery.sizeOf(context).width >= 1200) {
            return Column(children: [
              search,
              Expanded(child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                for (final st in tabs.take(4)) Expanded(child: Container(
                  margin: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(14)),
                  child: Column(children: [
                    Padding(padding: const EdgeInsets.all(12), child: Row(children: [
                      Container(width: 10, height: 10, decoration: BoxDecoration(color: DashboardColors.of(st), shape: BoxShape.circle)),
                      const SizedBox(width: 8),
                      Expanded(child: Text(st.label, style: const TextStyle(fontWeight: FontWeight.w800))),
                      Text('${of(st).length}', style: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w700)),
                    ])),
                    Expanded(child: _list(of(st), compact: true)),
                  ]),
                )),
              ])),
            ]);
          }
          return DefaultTabController(
            length: tabs.length,
            child: Column(children: [
              search,
              TabBar(
                isScrollable: true, tabAlignment: TabAlignment.start,
                labelStyle: const TextStyle(fontWeight: FontWeight.w800),
                tabs: [for (final st in tabs) Tab(text: '${st == OrderStatus.deliveredPaid ? 'Delivered' : st.label} (${of(st).length})')],
              ),
              Expanded(child: TabBarView(children: [for (final st in tabs) _list(of(st))])),
            ]),
          );
        },
      );

  Widget _list(List<ShopOrder> list, {bool compact = false}) {
    if (list.isEmpty) {
      return const Center(child: Padding(padding: EdgeInsets.all(24),
          child: Text('No orders here', style: TextStyle(color: AppColors.muted))));
    }
    return ListView.separated(
      padding: EdgeInsets.fromLTRB(compact ? 8 : 12, 8, compact ? 8 : 12, 96),
      itemCount: list.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, i) => Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 760),
          child: OrderCard(o: list[i]))),
    );
  }
}

class OrderCard extends ConsumerWidget {
  final ShopOrder o;
  const OrderCard({super.key, required this.o});

  String _ago(DateTime? d) {
    if (d == null) return 'just now';
    final m = DateTime.now().difference(d).inMinutes;
    if (m < 60) return '${m < 1 ? 1 : m} min ago';
    if (m < 60 * 24) return '${m ~/ 60} h ago';
    return '${d.day}/${d.month}/${d.year}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.read(repoProvider);
    final next = o.status.next;
    final open = o.status != OrderStatus.deliveredPaid && o.status != OrderStatus.cancelled;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text('#${o.ref}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
            Text(naira(o.total), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
          ]),
          const SizedBox(height: 2),
          Text('${_ago(o.createdAt)} · ${o.items.fold<int>(0, (s, e) => s + e.qty)} item(s)',
              style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
          const Divider(height: 18),
          Row(children: [
            const Icon(Icons.person_outline, size: 18, color: AppColors.muted),
            const SizedBox(width: 6),
            Expanded(child: Text('${o.customerName} · ${o.phone}', style: const TextStyle(fontWeight: FontWeight.w600))),
            InkWell(onTap: () => launchUrl(Uri.parse('tel:${o.phone}')),
                child: const Padding(padding: EdgeInsets.all(4), child: Icon(Icons.call, size: 20, color: AppColors.success))),
          ]),
          const SizedBox(height: 4),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.place_outlined, size: 18, color: AppColors.muted),
            const SizedBox(width: 6),
            Expanded(child: Text('${o.area} · ${o.address}${o.landmark.isEmpty ? '' : ' (near ${o.landmark})'}')),
          ]),
          const SizedBox(height: 8),
          for (final it in o.items) Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Row(children: [
              Expanded(child: Text('${it.qty}× ${it.name}', style: const TextStyle(fontSize: 13.5))),
              Text(naira(it.lineTotal), style: const TextStyle(fontSize: 13.5)),
            ]),
          ),
          if (o.deliveryFee > 0) Row(children: [
            const Expanded(child: Text('Delivery', style: TextStyle(fontSize: 13.5, color: AppColors.muted))),
            Text(naira(o.deliveryFee), style: const TextStyle(fontSize: 13.5, color: AppColors.muted)),
          ]),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            Pill(o.paidOnline ? 'Paid online' : 'Pay on delivery · ${o.paymentMethod == 'transfer' ? 'transfer' : 'cash'}',
                color: o.paidOnline ? AppColors.success : AppColors.orangeDark),
            Pill(o.riderName == null || o.riderName!.isEmpty ? 'No rider yet' : 'Rider: ${o.riderName}',
                color: o.riderName == null ? AppColors.muted : AppColors.info),
          ]),
          if (o.status == OrderStatus.newOrder) Padding(padding: const EdgeInsets.only(top: 8), child: _PriceCheck(o)),
          if (open) ...[
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: OutlinedButton.icon(
                  icon: const Icon(Icons.two_wheeler, size: 18),
                  label: Text(o.riderName == null ? 'Assign rider' : 'Change rider'),
                  onPressed: () => _assign(context, repo))),
              const SizedBox(width: 8),
              if (next != null) Expanded(child: FilledButton(
                  onPressed: () async {
                    if (next == OrderStatus.deliveredPaid &&
                        !await confirm(context, 'Delivered & paid?', 'Confirm ${naira(o.toCollect)} was collected for #${o.ref}.', ok: 'Yes, paid', danger: false)) { return; }
                    await repo.setStatus(o.id, next);
                  },
                  child: Text(next == OrderStatus.deliveredPaid ? 'Delivered & paid' : next.label, maxLines: 1, overflow: TextOverflow.ellipsis))),
            ]),
            if (o.status == OrderStatus.newOrder || o.status == OrderStatus.pickedUp)
              Align(alignment: Alignment.centerLeft, child: TextButton(
                style: TextButton.styleFrom(foregroundColor: AppColors.danger),
                onPressed: () async {
                  if (await confirm(context, 'Cancel order?', 'Cancel #${o.ref}? Stock is put back.', ok: 'Cancel order')) {
                    await repo.cancelOrder(o);
                  }
                },
                child: const Text('Cancel order'))),
          ],
        ]),
      ),
    );
  }

  Future<void> _assign(BuildContext context, Repo repo) async {
    try {
      final riders = await db.collection('staff').where('role', isEqualTo: 'rider').get();
      final active = riders.docs.where((d) => d.data()['active'] == true).toList();
      if (!context.mounted) return;
      if (active.isEmpty) { toast(context, 'No riders yet. Add one in Staff.'); return; }
      final pick = await showModalBottomSheet<(String, String)>(context: context, showDragHandle: true, builder: (c) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          const Padding(padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text('Assign rider', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
          for (final r in active) ListTile(
            leading: const CircleAvatar(child: Icon(Icons.two_wheeler)),
            title: Text((r.data()['name'] ?? r.data()['email'] ?? r.id).toString()),
            subtitle: Text((r.data()['phone'] ?? '').toString()),
            trailing: r.id == o.riderId ? const Icon(Icons.check, color: AppColors.success) : null,
            onTap: () => Navigator.pop(c, (r.id, (r.data()['name'] ?? r.data()['email'] ?? '').toString())),
          ),
        ]),
      ));
      if (pick == null) return;
      await repo.assignRider(o.id, pick.$1, pick.$2);
      if (context.mounted) toast(context, 'Assigned to ${pick.$2}');
    } catch (e) {
      if (context.mounted) toast(context, 'Could not assign: $e');
    }
  }
}

/// Spark mode has no server price check, so the board compares order prices with current prices.
class _PriceCheck extends StatefulWidget {
  final ShopOrder o;
  const _PriceCheck(this.o);
  @override
  State<_PriceCheck> createState() => _PC();
}

class _PC extends State<_PriceCheck> {
  late final Future<List<String>> f = () async {
    final bad = <String>[];
    for (final it in widget.o.items) {
      final d = await db.doc('products/${it.productId}').get();
      final cur = d.exists ? Product.fromDoc(d).currentPrice : null;
      if (cur != it.price) bad.add('${it.name}: ordered at ${naira(it.price)}, now ${cur == null ? 'deleted' : naira(cur)}');
    }
    return bad;
  }();
  @override
  Widget build(BuildContext context) => FutureBuilder<List<String>>(
        future: f,
        builder: (_, s) => s.data == null ? const SizedBox.shrink() : s.data!.isEmpty
            ? const Text('✓ Prices match the shop', style: TextStyle(color: AppColors.success, fontSize: 12.5))
            : Text('⚠ Check price: ${s.data!.join('; ')}', style: const TextStyle(color: AppColors.danger, fontSize: 12.5)),
      );
}
