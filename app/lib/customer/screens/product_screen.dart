import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../shared/models/product.dart';
import '../../shared/money.dart';
import '../../shared/services/cart.dart';
import '../../shared/services/repo.dart';
import '../../shared/services/whatsapp.dart';
import '../../shared/theme/app_theme.dart';

class ProductScreen extends ConsumerWidget {
  final String productId;
  const ProductScreen({super.key, required this.productId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(repoProvider);
    return StreamBuilder<Product>(
      stream: repo.product(productId),
      builder: (context, s) {
        if (!s.hasData) return const Scaffold(body: Center(child: CircularProgressIndicator()));
        final p = s.data!;
        return Scaffold(
          appBar: AppBar(actions: [
            IconButton(icon: const Icon(Icons.share_outlined), onPressed: () => shareProduct(p)),
          ]),
          body: ListView(children: [
            AspectRatio(
              aspectRatio: 1,
              child: PageView(children: [
                for (final (i, img) in (p.images.isEmpty ? [''] : p.images).indexed)
                  Hero(tag: i == 0 ? 'p-${p.id}' : 'p-${p.id}-$i', child: img.isEmpty
                      ? Container(color: AppColors.surface)
                      : CachedNetworkImage(imageUrl: img, fit: BoxFit.cover)),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Row(children: [
                  Text(naira(p.currentPrice), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                  const SizedBox(width: 8),
                  if ((p.oldPrice ?? 0) > p.currentPrice)
                    Text(naira(p.oldPrice!), style: const TextStyle(
                        decoration: TextDecoration.lineThrough, color: AppColors.muted)),
                ]),
                const SizedBox(height: 6),
                Text(p.inStock ? 'In stock · Pay on delivery in Kano' : 'Out of stock',
                    style: TextStyle(color: p.inStock ? AppColors.success : Colors.red)),
                const SizedBox(height: 16),
                Text(p.description),
              ]),
            ),
          ]),
          bottomNavigationBar: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(children: [
                StreamBuilder(
                  stream: repo.settings(),
                  builder: (_, st) => IconButton.outlined(
                    icon: const Icon(Icons.chat_outlined),
                    onPressed: st.data == null ? null : () =>
                        askOnWhatsApp(st.data!.whatsappNumber, 'Hello, I want: ${p.name} (${naira(p.currentPrice)})'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: !p.inStock ? null : () {
                      ref.read(cartProvider.notifier).add(p);
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                        content: const Text('Added to cart'),
                        action: SnackBarAction(label: 'View cart', onPressed: () => context.push('/cart'))));
                    },
                    child: const Text('Add to cart'),
                  ),
                ),
              ]),
            ),
          ),
        );
      },
    );
  }
}
