import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/config.dart';
import '../../shared/models/order.dart';
import '../../shared/money.dart';
import '../../shared/services/repo.dart';
import '../../shared/theme/app_theme.dart';
import '../widgets.dart';

class DashboardPage extends ConsumerStatefulWidget {
  const DashboardPage({super.key});
  @override
  ConsumerState<DashboardPage> createState() => _S();
}

class _S extends ConsumerState<DashboardPage> {
  late Future<Map<String, dynamic>> data = _load();
  Future<Map<String, dynamic>> _load() => kHasFunctions
      ? ref.read(repoProvider).dashboard().first
      : ref.read(repoProvider).dashboardLive();

  static Color statusColor(OrderStatus s) => DashboardColors.of(s);

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        onRefresh: () async { setState(() => data = _load()); await data; },
        child: FutureBuilder<Map<String, dynamic>>(
          future: data,
          builder: (_, s) {
            if (s.hasError) {
              return AdminPage(children: [SectionCard(title: 'Could not load dashboard', children: [Text('${s.error}')])]);
            }
            if (!s.hasData) return const Center(child: CircularProgressIndicator());
            final d = s.data!;
            final by = Map<String, int>.from(d['byStatus'] ?? {});
            final recent = (d['recent'] as List?)?.cast<ShopOrder>() ?? [];
            return AdminPage(
              header: Row(children: [
                const Expanded(child: Text('Overview', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
                TextButton.icon(onPressed: () => setState(() => data = _load()),
                    icon: const Icon(Icons.refresh, size: 18), label: const Text('Refresh')),
              ]),
              children: [
                TileGrid(children: [
                  StatCard(label: 'Expected profit', value: naira(d['expectedProfit'] ?? 0), icon: Icons.trending_up,
                      note: 'Open orders'),
                  StatCard(label: 'Profit collected', value: naira(d['profitCollected'] ?? 0), icon: Icons.savings_outlined,
                      color: AppColors.success, note: 'Sales ${naira(d['salesCollected'] ?? 0)}'),
                  StatCard(label: 'Products', value: '${d['productCount'] ?? 0}', icon: Icons.inventory_2_outlined,
                      color: AppColors.info, note: '${d['lowStock'] ?? 0} low stock · ${d['hiddenCount'] ?? 0} hidden'),
                  StatCard(label: 'Suppliers', value: '${d['supplierCount'] ?? 0}', icon: Icons.storefront_outlined,
                      color: Colors.purple, note: '${d['orderCount'] ?? 0} orders total'),
                ]),
                gap,
                SectionCard(title: 'Orders by status', children: [
                  for (final st in OrderStatus.values) Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(children: [
                      Container(width: 10, height: 10, decoration: BoxDecoration(color: statusColor(st), shape: BoxShape.circle)),
                      const SizedBox(width: 10),
                      Expanded(child: Text(st.label)),
                      Text('${by[st.key] ?? 0}', style: const TextStyle(fontWeight: FontWeight.w800)),
                    ]),
                  ),
                ]),
                gap,
                SectionCard(title: 'Recent orders', children: [
                  if (recent.isEmpty) const Text('No orders yet. They will show here as soon as customers order.',
                      style: TextStyle(color: AppColors.muted)),
                  for (final o in recent) ListTile(
                    contentPadding: EdgeInsets.zero, dense: true,
                    title: Text('#${o.ref} · ${o.customerName}', style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text('${o.area} · ${o.items.length} item(s)'),
                    trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text(naira(o.total), style: const TextStyle(fontWeight: FontWeight.w800)),
                      Pill(o.status.label, color: statusColor(o.status)),
                    ]),
                  ),
                ]),
              ],
            );
          },
        ),
      );
}

class DashboardColors {
  static Color of(OrderStatus s) => switch (s) {
        OrderStatus.newOrder => AppColors.orange,
        OrderStatus.pickedUp => AppColors.info,
        OrderStatus.outForDelivery => Colors.purple,
        OrderStatus.deliveredPaid => AppColors.success,
        OrderStatus.cancelled => AppColors.muted,
      };
}
