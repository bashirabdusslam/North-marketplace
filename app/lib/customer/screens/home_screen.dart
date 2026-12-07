import 'package:carousel_slider/carousel_slider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../shared/category_icons.dart';
import '../../shared/models/category.dart';
import '../../shared/models/product.dart';
import '../../shared/models/promotion.dart';
import '../../shared/services/cart.dart';
import '../../shared/services/repo.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/net_image.dart';
import '../../shared/widgets/product_card.dart';
import 'cart_screen.dart';
import 'orders_screen.dart';

/// Bottom-tab shell: Home · Categories · Cart · Orders.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});
  @override
  ConsumerState<HomeScreen> createState() => _Shell();
}

class _Shell extends ConsumerState<HomeScreen> {
  int tab = 0;
  @override
  Widget build(BuildContext context) {
    final cartCount = ref.watch(cartProvider).values.fold<int>(0, (s, e) => s + e.qty);
    return Scaffold(
      body: IndexedStack(index: tab, children: [
        _HomeTab(onSeeCategories: () => setState(() => tab = 1)),
        const _CategoriesTab(),
        CartScreen(inTab: true, onShop: () => setState(() => tab = 0)),
        OrdersScreen(inTab: true, onShop: () => setState(() => tab = 0)),
      ]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (v) => setState(() => tab = v),
        destinations: [
          const NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
          const NavigationDestination(icon: Icon(Icons.grid_view_outlined), selectedIcon: Icon(Icons.grid_view_rounded), label: 'Categories'),
          NavigationDestination(
            icon: Badge(isLabelVisible: cartCount > 0, label: Text('$cartCount'), child: const Icon(Icons.shopping_bag_outlined)),
            selectedIcon: Badge(isLabelVisible: cartCount > 0, label: Text('$cartCount'), child: const Icon(Icons.shopping_bag)),
            label: 'Cart'),
          const NavigationDestination(icon: Icon(Icons.receipt_long_outlined), selectedIcon: Icon(Icons.receipt_long), label: 'Orders'),
        ],
      ),
    );
  }
}

void openCategory(BuildContext context, Category c) => context.push('/c/${c.id}?name=${Uri.encodeComponent(c.name)}');

class _HomeTab extends ConsumerWidget {
  final VoidCallback onSeeCategories;
  const _HomeTab({required this.onSeeCategories});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(repoProvider);
    return SafeArea(
      bottom: false,
      child: CustomScrollView(slivers: [
        SliverToBoxAdapter(child: Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(width: 36, height: 36, alignment: Alignment.center,
                  decoration: BoxDecoration(color: AppColors.orange, borderRadius: BorderRadius.circular(10)),
                  child: const Text('N', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 20))),
              const SizedBox(width: 10),
              const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('North Marketplace', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.ink)),
                Text('Kano markets · Pay on delivery', style: TextStyle(fontSize: 12, color: AppColors.muted)),
              ])),
            ]),
            const SizedBox(height: 12),
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => context.push('/search'),
              child: Container(
                height: 46, padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(12)),
                child: const Row(children: [
                  Icon(Icons.search, color: AppColors.muted),
                  SizedBox(width: 10),
                  Text('Search flasks, food warmers, blenders…', style: TextStyle(color: AppColors.muted)),
                ]),
              ),
            ),
          ]),
        )),
        SliverToBoxAdapter(child: StreamBuilder<List<Promotion>>(
          stream: repo.banners(),
          builder: (_, s) {
            final b = s.data ?? [];
            if (b.isEmpty) return const _WelcomeBanner();
            return Padding(
              padding: const EdgeInsets.only(top: 12),
              child: CarouselSlider(
                options: CarouselOptions(aspectRatio: 2.4, autoPlay: b.length > 1, viewportFraction: .92, enlargeCenterPage: false),
                items: b.map((x) => GestureDetector(
                  onTap: x.link.isEmpty ? null : () => context.push(x.link),
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Stack(fit: StackFit.expand, children: [
                        NetImage(x.imageUrl),
                        if (x.title.isNotEmpty) Container(
                          decoration: const BoxDecoration(gradient: LinearGradient(
                              begin: Alignment.centerLeft, end: Alignment.centerRight,
                              colors: [Color(0xAA000000), Color(0x00000000)])),
                          padding: const EdgeInsets.all(16),
                          alignment: Alignment.bottomLeft,
                          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(x.title, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                            if (x.subtitle.isNotEmpty) Text(x.subtitle, style: const TextStyle(color: Colors.white70, fontSize: 13)),
                          ]),
                        ),
                      ]),
                    ),
                  ),
                )).toList(),
              ),
            );
          },
        )),
        SliverToBoxAdapter(child: StreamBuilder<List<Category>>(
          stream: repo.categories(),
          builder: (_, s) {
            final cats = s.data ?? [];
            if (cats.isEmpty) return const SizedBox(height: 8);
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _header('Shop by category', action: 'See all', onAction: onSeeCategories),
              SizedBox(
                height: 92,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  itemCount: cats.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 4),
                  itemBuilder: (_, i) => _CategoryBubble(c: cats[i]),
                ),
              ),
            ]);
          },
        )),
        ..._section(context, 'Featured', repo.featured(), emptyHint: null),
        ..._section(context, 'New arrivals', repo.newArrivals(),
            emptyHint: const EmptyState(icon: Icons.storefront_outlined, title: 'Products are coming soon',
                message: 'We are adding items from Kano markets. Check back shortly.')),
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ]),
    );
  }

  static Widget _header(String title, {String? action, VoidCallback? onAction}) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 8, 8),
        child: Row(children: [
          Expanded(child: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.ink))),
          if (action != null) TextButton(onPressed: onAction, child: Text(action)),
        ]),
      );

  List<Widget> _section(BuildContext context, String title, Stream<List<Product>> stream, {Widget? emptyHint}) => [
        SliverToBoxAdapter(child: StreamBuilder<List<Product>>(
          stream: stream,
          builder: (_, s) => (s.data?.isEmpty ?? true) && emptyHint == null ? const SizedBox.shrink() : _header(title),
        )),
        StreamBuilder<List<Product>>(
          stream: stream,
          builder: (context, s) {
            if (!s.hasData) {
              return const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())));
            }
            final items = s.data!;
            if (items.isEmpty) return SliverToBoxAdapter(child: emptyHint ?? const SizedBox.shrink());
            return SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              sliver: SliverGrid.builder(
                gridDelegate: productGridDelegate(),
                itemCount: items.length,
                itemBuilder: (_, i) => ProductCard(p: items[i], index: i, onTap: () => context.push('/p/${items[i].id}')),
              ),
            );
          },
        ),
      ];
}

class _WelcomeBanner extends StatelessWidget {
  const _WelcomeBanner();
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: const LinearGradient(colors: [AppColors.orange, Color(0xFFFFB25B)]),
        ),
        child: const Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Market prices, delivered', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
            SizedBox(height: 4),
            Text('Order now and pay when it reaches your door in Kano.', style: TextStyle(color: Colors.white, fontSize: 13)),
          ])),
          SizedBox(width: 8),
          Icon(Icons.delivery_dining, color: Colors.white, size: 52),
        ]),
      );
}

class _CategoryBubble extends StatelessWidget {
  final Category c;
  const _CategoryBubble({required this.c});
  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => openCategory(context, c),
        child: SizedBox(
          width: 76,
          child: Column(children: [
            Container(
              width: 54, height: 54,
              decoration: BoxDecoration(color: AppColors.orange.withValues(alpha: .1), shape: BoxShape.circle),
              clipBehavior: Clip.antiAlias,
              child: c.imageUrl.isNotEmpty ? NetImage(c.imageUrl) : Icon(categoryIcon(c.iconName), color: AppColors.orange),
            ),
            const SizedBox(height: 6),
            Text(c.name, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11.5, height: 1.15, color: AppColors.ink)),
          ]),
        ),
      );
}

class _CategoriesTab extends ConsumerWidget {
  const _CategoriesTab();
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(title: const Text('Categories')),
        body: StreamBuilder<List<Category>>(
          stream: ref.watch(repoProvider).categories(),
          builder: (_, s) {
            if (!s.hasData) return const Center(child: CircularProgressIndicator());
            final cats = s.data!;
            if (cats.isEmpty) return const EmptyState(icon: Icons.category_outlined, title: 'No categories yet');
            return ListView.separated(
              padding: const EdgeInsets.all(12),
              itemCount: cats.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (_, i) => Card(child: ListTile(
                onTap: () => openCategory(context, cats[i]),
                leading: CircleAvatar(backgroundColor: AppColors.orange.withValues(alpha: .1),
                    child: Icon(categoryIcon(cats[i].iconName), color: AppColors.orange)),
                title: Text(cats[i].name, style: const TextStyle(fontWeight: FontWeight.w700)),
                trailing: const Icon(Icons.chevron_right),
              )),
            );
          },
        ),
      );
}
