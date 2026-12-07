import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../shared/models/product.dart';
import '../../shared/services/repo.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/product_card.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});
  @override
  ConsumerState<SearchScreen> createState() => _S();
}

class _S extends ConsumerState<SearchScreen> {
  List<Product> results = [];
  String q = '';
  bool loading = false;
  Timer? _t;

  void _onChanged(String v) {
    q = v;
    _t?.cancel();
    _t = Timer(const Duration(milliseconds: 350), _run);
  }

  Future<void> _run() async {
    if (q.trim().length < 2) { setState(() => results = []); return; }
    setState(() => loading = true);
    final r = await ref.read(repoProvider).search(q);
    if (mounted) setState(() { results = r; loading = false; });
  }

  @override
  void dispose() { _t?.cancel(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(titleSpacing: 0, title: Padding(
          padding: const EdgeInsets.only(right: 12),
          child: TextField(
            autofocus: true, textInputAction: TextInputAction.search,
            decoration: const InputDecoration(hintText: 'Search products', prefixIcon: Icon(Icons.search)),
            onChanged: _onChanged, onSubmitted: (_) => _run(),
          ),
        )),
        body: loading
            ? const Center(child: CircularProgressIndicator())
            : results.isEmpty
                ? EmptyState(icon: Icons.search, title: q.trim().length < 2 ? 'What are you looking for?' : 'No results for "$q"',
                    message: q.trim().length < 2 ? 'Try "flask", "food warmer" or "blender".' : 'Try a shorter or different word.')
                : GridView.builder(
                    padding: const EdgeInsets.all(12),
                    gridDelegate: productGridDelegate(),
                    itemCount: results.length,
                    itemBuilder: (_, i) => ProductCard(p: results[i], index: i, onTap: () => context.push('/p/${results[i].id}')),
                  ),
      );
}
