import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/money.dart';
import '../../shared/services/repo.dart';
import '../../shared/config.dart';

class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => StreamBuilder<Map<String, dynamic>>(
        stream: kHasFunctions
            ? ref.watch(repoProvider).dashboard()
            // Spark: recount every 60 s while the dashboard is open.
            : Stream.periodic(const Duration(seconds: 60)).asyncMap((_) => ref.read(repoProvider).dashboardLive())
                .startWithFuture(ref.read(repoProvider).dashboardLive()),
        builder: (_, s) {
          final d = s.data ?? {};
          final tiles = [
            ('Products', '${d['productCount'] ?? 0}'),
            ('Suppliers', '${d['supplierCount'] ?? 0}'),
            ('Orders', '${d['orderCount'] ?? 0}'),
            ('Expected profit', naira(d['expectedProfit'] ?? 0)),
            ('Profit collected', naira(d['profitCollected'] ?? 0)),
          ];
          return Padding(
            padding: const EdgeInsets.all(24),
            child: Wrap(spacing: 16, runSpacing: 16, children: [
              for (final t in tiles) SizedBox(width: 220, child: Card(child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t.$1, style: const TextStyle(color: Colors.grey)),
                  const SizedBox(height: 6),
                  Text(t.$2, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
                ]),
              ))),
            ]),
          );
        },
      );
}

extension _StartWith<T> on Stream<T> {
  Stream<T> startWithFuture(Future<T> first) async* { yield await first; yield* this; }
}
