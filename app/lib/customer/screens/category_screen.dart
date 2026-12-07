import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../shared/models/product.dart';
import '../../shared/services/repo.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/product_card.dart';

class CategoryScreen extends ConsumerStatefulWidget {
  final String categoryId, title;
  const CategoryScreen({super.key, required this.categoryId, required this.title});
  @override
  ConsumerState<CategoryScreen> createState() => _S();
}

class _S extends ConsumerState<CategoryScreen> {
  String sort = 'new';
  late final stream = ref.read(repoProvider).byCategory(widget.categoryId);
  static const sorts = {'new': 'Newest', 'low': 'Price: low to high', 'high': 'Price: high to low'};

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.title.isEmpty ? 'Category' : widget.title)),
        body: StreamBuilder<List<Product>>(
          stream: stream,
          builder: (_, s) {
            if (!s.hasData) return const Center(child: CircularProgressIndicator());
            final items = [...s.data!];
            if (sort == 'low') items.sort((a, b) => a.currentPrice.compareTo(b.currentPrice));
            if (sort == 'high') items.sort((a, b) => b.currentPrice.compareTo(a.currentPrice));
            if (items.isEmpty) {
              return EmptyState(icon: Icons.inventory_2_outlined, title: 'No products here yet',
                  message: 'New items are added often. Check back soon.', actionLabel: 'Back to home', onAction: () => context.go('/'));
            }
            return CustomScrollView(slivers: [
              SliverToBoxAdapter(child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 8, 4),
                child: Row(children: [
                  Expanded(child: Text('${items.length} item(s)', style: const TextStyle(color: AppColors.muted))),
                  PopupMenuButton<String>(
                    onSelected: (v) => setState(() => sort = v),
                    itemBuilder: (_) => [for (final e in sorts.entries) CheckedPopupMenuItem(value: e.key, checked: sort == e.key, child: Text(e.value))],
                    child: Padding(padding: const EdgeInsets.all(8), child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.sort, size: 18), const SizedBox(width: 4),
                      Text(sorts[sort]!, style: const TextStyle(fontWeight: FontWeight.w600)),
                    ])),
                  ),
                ]),
              )),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
                sliver: SliverGrid.builder(
                  gridDelegate: productGridDelegate(),
                  itemCount: items.length,
                  itemBuilder: (_, i) => ProductCard(p: items[i], index: i, onTap: () => context.push('/p/${items[i].id}')),
                ),
              ),
            ]);
          },
        ),
      );
}
