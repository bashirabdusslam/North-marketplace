import 'package:flutter/material.dart';
import '../shared/services/auth.dart';
import '../shared/theme/app_theme.dart';
import 'pages/categories_page.dart';
import 'pages/customers_page.dart';
import 'pages/dashboard_page.dart';
import 'pages/notifications_page.dart';
import 'pages/orders_board_page.dart';
import 'pages/products_page.dart';
import 'pages/promotions_page.dart';
import 'pages/settings_page.dart';
import 'pages/staff_page.dart';
import 'pages/suppliers_page.dart';

class _Dest {
  final String label;
  final IconData icon, selected;
  final Widget page;
  final bool adminOnly;
  const _Dest(this.label, this.icon, this.selected, this.page, {this.adminOnly = false});
}

class AdminShell extends StatefulWidget {
  final String role;
  const AdminShell({super.key, required this.role});
  @override
  State<AdminShell> createState() => _S();
}

class _S extends State<AdminShell> {
  int i = 0;
  late final pages = <_Dest>[
    const _Dest('Dashboard', Icons.space_dashboard_outlined, Icons.space_dashboard, DashboardPage(), adminOnly: true),
    const _Dest('Orders', Icons.local_shipping_outlined, Icons.local_shipping, OrdersBoardPage()),
    _Dest('Products', Icons.inventory_2_outlined, Icons.inventory_2, ProductsPage(isAdmin: widget.role == 'admin')),
    const _Dest('Categories', Icons.category_outlined, Icons.category, CategoriesPage(), adminOnly: true),
    const _Dest('Suppliers', Icons.storefront_outlined, Icons.storefront, SuppliersPage(), adminOnly: true),
    const _Dest('Customers', Icons.people_outline, Icons.people, CustomersPage()),
    const _Dest('Promotions', Icons.campaign_outlined, Icons.campaign, PromotionsPage(), adminOnly: true),
    const _Dest('Notifications', Icons.notifications_outlined, Icons.notifications, NotificationsPage(), adminOnly: true),
    const _Dest('Staff', Icons.badge_outlined, Icons.badge, StaffPage(), adminOnly: true),
    const _Dest('Settings', Icons.settings_outlined, Icons.settings, SettingsPage(), adminOnly: true),
  ].where((p) => widget.role == 'admin' || !p.adminOnly).toList();

  static const _bottomCount = 4; // first 4 pages on the phone bar, the rest under "More"

  void _go(int v) => setState(() => i = v);

  Future<void> _more(BuildContext context) async {
    final v = await showModalBottomSheet<int>(
      context: context, showDragHandle: true,
      builder: (c) => SafeArea(child: GridView.count(
        crossAxisCount: 3, shrinkWrap: true, padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
        childAspectRatio: 1.25,
        children: [
          for (var k = _bottomCount; k < pages.length; k++) InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => Navigator.pop(c, k),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Container(padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: k == i ? AppColors.orange : AppColors.orange.withValues(alpha: .1), borderRadius: BorderRadius.circular(14)),
                  child: Icon(pages[k].icon, color: k == i ? Colors.white : AppColors.orange)),
              const SizedBox(height: 6),
              Text(pages[k].label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
            ]),
          ),
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () { Navigator.pop(c); auth.signOut(); },
            child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Padding(padding: EdgeInsets.all(12), child: Icon(Icons.logout, color: AppColors.danger)),
              Text('Sign out', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: AppColors.danger)),
            ]),
          ),
        ],
      )),
    );
    if (v != null) _go(v);
  }

  Widget _brand({bool compact = false}) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 32, height: 32, alignment: Alignment.center,
            decoration: BoxDecoration(color: AppColors.orange, borderRadius: BorderRadius.circular(9)),
            child: const Text('N', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18))),
        if (!compact) ...[
          const SizedBox(width: 10),
          const Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text('North Marketplace', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppColors.ink)),
            Text('Admin', style: TextStyle(fontSize: 12, color: AppColors.muted)),
          ]),
        ],
      ]);

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final page = KeyedSubtree(key: ValueKey(i), child: pages[i].page);
    if (w < 760) {
      final hasMore = pages.length > _bottomCount + 1;
      final barCount = hasMore ? _bottomCount : pages.length;
      final selected = i < barCount ? i : barCount; // "More" highlighted when on an overflow page
      return Scaffold(
        appBar: AppBar(
          titleSpacing: 12,
          title: Row(children: [_brand(compact: true), const SizedBox(width: 10), Text(pages[i].label)]),
          actions: [if (!hasMore) IconButton(tooltip: 'Sign out', icon: const Icon(Icons.logout), onPressed: () => auth.signOut())],
        ),
        body: page,
        bottomNavigationBar: NavigationBar(
          selectedIndex: selected,
          onDestinationSelected: (v) => v == barCount && hasMore ? _more(context) : _go(v),
          destinations: [
            for (var k = 0; k < barCount; k++)
              NavigationDestination(icon: Icon(pages[k].icon), selectedIcon: Icon(pages[k].selected), label: pages[k].label),
            if (hasMore) const NavigationDestination(icon: Icon(Icons.grid_view_outlined), selectedIcon: Icon(Icons.grid_view_rounded), label: 'More'),
          ],
        ),
      );
    }
    return Scaffold(
      body: Row(children: [
        Container(
          color: Colors.white,
          child: NavigationRail(
            backgroundColor: Colors.white,
            extended: w > 1100,
            minExtendedWidth: 220,
            selectedIndex: i,
            onDestinationSelected: _go,
            indicatorColor: AppColors.orange.withValues(alpha: .15),
            leading: Padding(padding: const EdgeInsets.fromLTRB(8, 16, 8, 16), child: _brand(compact: w <= 1100)),
            trailing: Expanded(child: Align(alignment: Alignment.bottomCenter, child: Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: IconButton(tooltip: 'Sign out', icon: const Icon(Icons.logout), onPressed: () => auth.signOut())))),
            destinations: [for (final p in pages)
              NavigationRailDestination(icon: Icon(p.icon), selectedIcon: Icon(p.selected), label: Text(p.label))],
          ),
        ),
        const VerticalDivider(width: 1),
        Expanded(child: Column(children: [
          Container(
            height: 60, color: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 24), alignment: Alignment.centerLeft,
            child: Text(pages[i].label, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          ),
          const Divider(height: 1),
          Expanded(child: page),
        ])),
      ]),
    );
  }
}
