import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../shared/models/product.dart';
import '../../shared/services/repo.dart';
import '../../shared/widgets/product_card.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});
  @override
  ConsumerState<SearchScreen> createState() => _S();
}

class _S extends ConsumerState<SearchScreen> {
  List<Product> results = [];
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: TextField(
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Search products'),
          onSubmitted: (q) async {
            final r = await ref.read(repoProvider).search(q);
            setState(() => results = r);
          },
        )),
        body: GridView.builder(
          padding: const EdgeInsets.all(12),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2, childAspectRatio: .62, mainAxisSpacing: 8, crossAxisSpacing: 8),
          itemCount: results.length,
          itemBuilder: (_, i) => ProductCard(p: results[i], index: i, onTap: () => context.push('/p/${results[i].id}')),
        ),
      );
}
