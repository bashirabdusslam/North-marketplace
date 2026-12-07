import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../models/product.dart';
import '../money.dart';
import '../theme/app_theme.dart';
import 'net_image.dart';

/// Grid delegate sized for small phones (Redmi 13C ≈ 360dp wide): 2 columns, more on wide screens.
SliverGridDelegate productGridDelegate() => const SliverGridDelegateWithMaxCrossAxisExtent(
    maxCrossAxisExtent: 220, childAspectRatio: .64, mainAxisSpacing: 10, crossAxisSpacing: 10);

class ProductCard extends StatelessWidget {
  final Product p;
  final VoidCallback onTap;
  final int index;
  const ProductCard({super.key, required this.p, required this.onTap, this.index = 0});

  @override
  Widget build(BuildContext context) {
    final discount = (p.oldPrice ?? 0) > p.currentPrice ? (100 - p.currentPrice * 100 / p.oldPrice!).round() : 0;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFEDEDED))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(
              child: Stack(fit: StackFit.expand, children: [
                NetImage(p.images.isEmpty ? '' : p.images.first),
                if (discount > 0) Positioned(left: 8, top: 8, child: _badge('-$discount%', AppColors.orange)),
                if (!p.inStock) Positioned(left: 8, bottom: 8, child: _badge('Out of stock', Colors.black87)),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(
                  height: 34,
                  child: Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13, height: 1.3, color: AppColors.ink)),
                ),
                const SizedBox(height: 4),
                Row(children: [
                  Flexible(child: Text(naira(p.currentPrice), maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppColors.ink))),
                  if (discount > 0) ...[
                    const SizedBox(width: 6),
                    Flexible(child: Text(naira(p.oldPrice!), maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(decoration: TextDecoration.lineThrough, color: AppColors.muted, fontSize: 11))),
                  ],
                ]),
              ]),
            ),
          ]),
        ),
      ),
    ).animate().fadeIn(delay: (30 * (index % 10)).ms, duration: 250.ms);
  }

  Widget _badge(String t, Color c) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(6)),
        child: Text(t, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
      );
}
