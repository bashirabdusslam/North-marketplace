import 'package:cached_network_image/cached_network_image.dart';
import 'package:carousel_slider/carousel_slider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../shared/models/product.dart';
import '../../shared/services/cart.dart';
import '../../shared/services/repo.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/widgets/product_card.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(repoProvider);
    final cartCount = ref.watch(cartProvider).values.fold<int>(0, (s, e) => s + e.qty);

    return Scaffold(
      appBar: AppBar(
        title: const Text('North Marketplace', style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          IconButton(icon: const Icon(Icons.receipt_long_outlined), onPressed: () => context.push('/orders')),
          IconButton(
            icon: Badge(isLabelVisible: cartCount > 0, label: Text('$cartCount'),
                child: const Icon(Icons.shopping_bag_outlined)),
            onPressed: () => context.push('/cart')),
        ],
      ),
      body: CustomScrollView(slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: TextField(
              readOnly: true, onTap: () => context.push('/search'),
              decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search Ankara, blenders, pots…'),
            ),
          ),
        ),
        // Banners
        SliverToBoxAdapter(
          child: StreamBuilder(
            stream: repo.banners(),
            builder: (_, s) {
              final b = s.data ?? [];
              if (b.isEmpty) return const SizedBox.shrink();
              return CarouselSlider(
                options: CarouselOptions(height: 150, autoPlay: true, viewportFraction: .9),
                items: b.map((x) => ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: CachedNetworkImage(imageUrl: x['imageUrl'] ?? '', fit: BoxFit.cover, width: double.infinity))).toList(),
              );
            },
          ),
        ),
        // Categories
        SliverToBoxAdapter(
          child: SizedBox(
            height: 56,
            child: StreamBuilder(
              stream: repo.categories(),
              builder: (_, s) => ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                children: (s.data ?? []).map((c) => Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ActionChip(label: Text(c.name),
                      onPressed: () => context.push('/c/${c.id}?name=${Uri.encodeComponent(c.name)}')),
                )).toList(),
              ),
            ),
          ),
        ),
        _section('Featured', repo.featured()),
        _section('New arrivals', repo.newArrivals()),
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ]),
    );
  }

  Widget _section(String title, Stream<List<Product>> stream) => SliverMainAxisGroup(slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.ink)),
          ),
        ),
        StreamBuilder<List<Product>>(
          stream: stream,
          builder: (context, s) => SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            sliver: SliverGrid.builder(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2, childAspectRatio: .62, mainAxisSpacing: 8, crossAxisSpacing: 8),
              itemCount: s.data?.length ?? 0,
              itemBuilder: (_, i) => ProductCard(p: s.data![i], index: i,
                  onTap: () => context.push('/p/${s.data![i].id}')),
            ),
          ),
        ),
      ]);
}
