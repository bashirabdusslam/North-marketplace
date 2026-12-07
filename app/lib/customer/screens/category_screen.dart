import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../shared/models/product.dart';
import '../../shared/services/repo.dart';
import '../../shared/widgets/product_card.dart';

class CategoryScreen extends ConsumerStatefulWidget {
  final String categoryId, title;
  const CategoryScreen({super.key, required this.categoryId, required this.title});
  @override
  ConsumerState<CategoryScreen> createState() => _S();
}

class _S extends ConsumerState<CategoryScreen> {
  String sort = 'new';
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title), actions: [
        PopupMenuButton<String>(
          icon: const Icon(Icons.sort), onSelected: (v) => setState(() => sort = v),
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'new', child: Text('Newest')),
            PopupMenuItem(value: 'low', child: Text('Price: low to high')),
            PopupMenuItem(value: 'high', child: Text('Price: high to low')),
          ]),
      ]),
      body: StreamBuilder<List<Product>>(
        stream: ref.watch(repoProvider).byCategory(widget.categoryId),
        builder: (_, s) {
          final items = [...?s.data];
          if (sort == 'low') items.sort((a, b) => a.currentPrice.compareTo(b.currentPrice));
          if (sort == 'high') items.sort((a, b) => b.currentPrice.compareTo(a.currentPrice));
          if (s.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          if (items.isEmpty) return const Center(child: Text('No products yet'));
          return GridView.builder(
            padding: const EdgeInsets.all(12),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2, childAspectRatio: .62, mainAxisSpacing: 8, crossAxisSpacing: 8),
            itemCount: items.length,
            itemBuilder: (_, i) => ProductCard(p: items[i], index: i, onTap: () => context.push('/p/${items[i].id}')),
          );
        },
      ),
    );
  }
}
