import 'package:flutter/material.dart';
import '../shared/services/auth.dart';
import 'pages/dashboard_page.dart';
import 'pages/orders_board_page.dart';
import 'pages/products_page.dart';
import 'pages/placeholder_page.dart';
import 'pages/settings_page.dart';

class AdminShell extends StatefulWidget {
  final String role;
  const AdminShell({super.key, required this.role});
  @override
  State<AdminShell> createState() => _S();
}

class _S extends State<AdminShell> {
  int i = 0;
  late final pages = <(String, IconData, Widget, bool)>[
    ('Dashboard', Icons.space_dashboard_outlined, const DashboardPage(), true),
    ('Orders', Icons.local_shipping_outlined, const OrdersBoardPage(), false),
    ('Products', Icons.inventory_2_outlined, const ProductsPage(), false),
    ('Categories', Icons.category_outlined, const PlaceholderPage('Categories'), true),
    ('Suppliers', Icons.storefront_outlined, const PlaceholderPage('Suppliers'), true),
    ('Customers', Icons.people_outline, const PlaceholderPage('Customers'), false),
    ('Promotions', Icons.campaign_outlined, const PlaceholderPage('Promotions'), true),
    ('Notifications', Icons.notifications_outlined, const PlaceholderPage('Push notifications'), true),
    ('Staff', Icons.badge_outlined, const PlaceholderPage('Staff & roles'), true),
    ('Settings', Icons.settings_outlined, const SettingsPage(), true),
  ].where((p) => widget.role == 'admin' || !p.$4).toList();

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Row(children: [
          NavigationRail(
            extended: MediaQuery.of(context).size.width > 1000,
            selectedIndex: i,
            onDestinationSelected: (v) => setState(() => i = v),
            leading: const Padding(
              padding: EdgeInsets.all(12),
              child: Text('North Marketplace', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
            trailing: IconButton(icon: const Icon(Icons.logout), onPressed: () => auth.signOut()),
            destinations: [for (final p in pages) NavigationRailDestination(icon: Icon(p.$2), label: Text(p.$1))],
          ),
          const VerticalDivider(width: 1),
          Expanded(child: pages[i].$3),
        ]),
      );
}
