import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../shared/models/product.dart';
import '../../shared/money.dart';
import '../../shared/services/cart.dart';
import '../../shared/services/repo.dart';
import '../../shared/services/whatsapp.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/net_image.dart';

class ProductScreen extends ConsumerStatefulWidget {
  final String productId;
  const ProductScreen({super.key, required this.productId});
  @override
  ConsumerState<ProductScreen> createState() => _S();
}

class _S extends ConsumerState<ProductScreen> {
  int page = 0, qty = 1;
  late final stream = ref.read(repoProvider).product(widget.productId);

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(repoProvider);
    return StreamBuilder<Product>(
      stream: stream,
      builder: (context, s) {
        if (s.hasError) {
          return Scaffold(appBar: AppBar(), body: const EmptyState(icon: Icons.search_off, title: 'Product not available',
              message: 'It may have been removed.'));
        }
        if (!s.hasData) return const Scaffold(body: Center(child: CircularProgressIndicator()));
        final p = s.data!;
        final imgs = p.images.isEmpty ? [''] : p.images;
        final maxQty = p.stock < 1 ? 1 : p.stock;
        final discount = (p.oldPrice ?? 0) > p.currentPrice ? (100 - p.currentPrice * 100 / p.oldPrice!).round() : 0;
        return Scaffold(
          backgroundColor: Colors.white,
          appBar: AppBar(actions: [
            IconButton(icon: const Icon(Icons.share_outlined), onPressed: () => shareProduct(p)),
            IconButton(icon: const Icon(Icons.shopping_bag_outlined), onPressed: () => context.push('/cart')),
          ]),
          body: ListView(children: [
            AspectRatio(
              aspectRatio: 1,
              child: Stack(children: [
                PageView.builder(
                  itemCount: imgs.length,
                  onPageChanged: (v) => setState(() => page = v),
                  itemBuilder: (_, i) => GestureDetector(
                    onTap: imgs[i].isEmpty ? null : () => _zoom(context, imgs, i),
                    child: NetImage(imgs[i], fit: BoxFit.cover, width: double.infinity),
                  ),
                ),
                if (imgs.length > 1) Positioned(
                  bottom: 12, left: 0, right: 0,
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    for (var i = 0; i < imgs.length; i++) AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: i == page ? 18 : 7, height: 7,
                      decoration: BoxDecoration(color: i == page ? AppColors.orange : Colors.white,
                          borderRadius: BorderRadius.circular(4), boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 2)]),
                    ),
                  ]),
                ),
                if (imgs.length > 1) Positioned(top: 12, right: 12, child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(12)),
                  child: Text('${page + 1}/${imgs.length}', style: const TextStyle(color: Colors.white, fontSize: 12)),
                )),
              ]),
            ),
            if (imgs.length > 1) SizedBox(
              height: 64,
              child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.fromLTRB(12, 8, 12, 0), children: [
                for (var i = 0; i < imgs.length; i++) Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Container(
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: i == page ? AppColors.orange : AppColors.line, width: 2)),
                    child: ClipRRect(borderRadius: BorderRadius.circular(6), child: NetImage(imgs[i], width: 52, height: 52)),
                  ),
                ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.ink, height: 1.25)),
                const SizedBox(height: 10),
                Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 10, children: [
                  Text(naira(p.currentPrice), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: AppColors.ink)),
                  if (discount > 0) Text(naira(p.oldPrice!), style: const TextStyle(
                      decoration: TextDecoration.lineThrough, color: AppColors.muted, fontSize: 15)),
                  if (discount > 0) Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(color: AppColors.orange.withValues(alpha: .12), borderRadius: BorderRadius.circular(6)),
                    child: Text('-$discount%', style: const TextStyle(color: AppColors.orangeDark, fontWeight: FontWeight.w800))),
                ]),
                const SizedBox(height: 12),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  _info(p.inStock ? Icons.check_circle_outline : Icons.cancel_outlined,
                      p.inStock ? (p.stock <= 3 ? 'Only ${p.stock} left' : 'In stock') : 'Out of stock',
                      p.inStock ? AppColors.success : AppColors.danger),
                  _info(Icons.payments_outlined, 'Pay on delivery', AppColors.info),
                  _info(Icons.delivery_dining, 'Delivery in Kano', AppColors.orangeDark),
                ]),
                if (p.inStock) ...[
                  const SizedBox(height: 18),
                  Row(children: [
                    const Text('Quantity', style: TextStyle(fontWeight: FontWeight.w700)),
                    const Spacer(),
                    _QtyStepper(qty: qty, onChanged: (v) => setState(() => qty = v.clamp(1, maxQty))),
                  ]),
                ],
                if (p.description.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  const Text('Description', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  const SizedBox(height: 6),
                  Text(p.description, style: const TextStyle(height: 1.5, color: Color(0xFF3A3A3C))),
                ],
              ]),
            ),
          ]),
          bottomNavigationBar: Container(
            decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: AppColors.line))),
            child: SafeArea(child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Row(children: [
                StreamBuilder(
                  stream: repo.settings(),
                  builder: (_, st) => SizedBox(width: 50, height: 48, child: OutlinedButton(
                    style: OutlinedButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(48, 48)),
                    onPressed: (st.data?.whatsappNumber ?? '').isEmpty ? null : () =>
                        askOnWhatsApp(st.data!.whatsappNumber, 'Hello, I want: ${p.name} (${naira(p.currentPrice)})'),
                    child: const Icon(Icons.chat_outlined, color: AppColors.success),
                  )),
                ),
                const SizedBox(width: 8),
                Expanded(child: OutlinedButton(
                  onPressed: !p.inStock ? null : () {
                    ref.read(cartProvider.notifier).add(p, qty: qty);
                    ScaffoldMessenger.of(context)..hideCurrentSnackBar()..showSnackBar(SnackBar(
                      content: Text('Added $qty to cart'),
                      action: SnackBarAction(label: 'View cart', onPressed: () => context.push('/cart'))));
                  },
                  child: const Text('Add to cart'),
                )),
                const SizedBox(width: 8),
                Expanded(child: FilledButton(
                  onPressed: !p.inStock ? null : () {
                    ref.read(cartProvider.notifier).add(p, qty: qty);
                    context.push('/checkout');
                  },
                  child: const Text('Buy now'),
                )),
              ]),
            )),
          ),
        );
      },
    );
  }

  Widget _info(IconData i, String t, Color c) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: c.withValues(alpha: .08), borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(i, size: 16, color: c), const SizedBox(width: 5),
          Text(t, style: TextStyle(color: c, fontWeight: FontWeight.w600, fontSize: 12.5)),
        ]),
      );

  void _zoom(BuildContext context, List<String> imgs, int start) => Navigator.of(context).push(MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
          body: PageView(controller: PageController(initialPage: start), children: [
            for (final u in imgs) InteractiveViewer(maxScale: 4, child: Center(child: NetImage(u, fit: BoxFit.contain))),
          ]),
        ),
      ));
}

class _QtyStepper extends StatelessWidget {
  final int qty;
  final ValueChanged<int> onChanged;
  const _QtyStepper({required this.qty, required this.onChanged});
  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(border: Border.all(color: AppColors.line), borderRadius: BorderRadius.circular(12)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.remove, size: 18), onPressed: () => onChanged(qty - 1)),
          SizedBox(width: 28, child: Text('$qty', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800))),
          IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.add, size: 18), onPressed: () => onChanged(qty + 1)),
        ]),
      );
}
