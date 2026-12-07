import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../shared/models/order.dart';
import '../../shared/money.dart';
import '../../shared/services/repo.dart';
import '../../shared/theme/app_theme.dart';
import '../widgets.dart';

class _Cust {
  final String name, phone, area, address;
  int orders = 0, spent = 0;
  DateTime? last;
  _Cust(this.name, this.phone, this.area, this.address);
}

/// Customers worked out from orders (grouped by phone number).
class CustomersPage extends StatefulWidget {
  const CustomersPage({super.key});
  @override
  State<CustomersPage> createState() => _S();
}

class _S extends State<CustomersPage> {
  String q = '';
  @override
  Widget build(BuildContext context) => StreamBuilder<List<ShopOrder>>(
        stream: RepoAccess.repo.allOrders(),
        builder: (_, s) {
          if (s.hasError) return Center(child: Text('Error: ${s.error}'));
          if (!s.hasData) return const Center(child: CircularProgressIndicator());
          final map = <String, _Cust>{};
          for (final o in s.data!) { // newest first, so the first seen name/address is the latest
            final key = o.phone.replaceAll(RegExp(r'[^0-9]'), '');
            final c = map.putIfAbsent(key.isEmpty ? o.customerId : key, () => _Cust(o.customerName, o.phone, o.area, o.address));
            c.orders++;
            if (o.status == OrderStatus.deliveredPaid) c.spent += o.total;
            c.last ??= o.createdAt;
          }
          final t = q.trim().toLowerCase();
          final list = map.values.where((c) => t.isEmpty || '${c.name} ${c.phone} ${c.area}'.toLowerCase().contains(t)).toList();
          return AdminPage(
            header: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TextField(decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search name, phone or area'),
                  onChanged: (v) => setState(() => q = v)),
              const SizedBox(height: 8),
              Text('${map.length} customers', style: const TextStyle(color: AppColors.muted)),
            ]),
            children: [
              if (map.isEmpty) const SectionCard(title: 'No customers yet', children: [Text('Customers appear here after their first order.')]),
              for (final c in list) Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
                  child: Row(children: [
                    CircleAvatar(backgroundColor: AppColors.orange.withValues(alpha: .12),
                        child: Text(c.name.isEmpty ? '?' : c.name[0].toUpperCase(),
                            style: const TextStyle(color: AppColors.orangeDark, fontWeight: FontWeight.w800))),
                    const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(c.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text('${c.phone} · ${c.area}', style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                      Text('${c.orders} order(s) · paid ${naira(c.spent)}', style: const TextStyle(fontSize: 13)),
                    ])),
                    IconButton(icon: const Icon(Icons.call_outlined, color: AppColors.success),
                        onPressed: () => launchUrl(Uri.parse('tel:${c.phone}'))),
                    IconButton(icon: const Icon(Icons.chat_outlined, color: AppColors.success), onPressed: () {
                      var n = c.phone.replaceAll(RegExp(r'[^0-9]'), '');
                      if (n.startsWith('0')) n = '234${n.substring(1)}';
                      launchUrl(Uri.parse('https://wa.me/$n'), mode: LaunchMode.externalApplication);
                    }),
                  ]),
                )),
              ),
            ],
          );
        },
      );
}
