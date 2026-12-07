import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../models/product.dart';
import '../money.dart';
import '../theme/app_theme.dart';

class ProductCard extends StatelessWidget {
  final Product p;
  final VoidCallback onTap;
  final int index;
  const ProductCard({super.key, required this.p, required this.onTap, this.index = 0});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AspectRatio(
            aspectRatio: 1,
            child: Hero(
              tag: 'p-${p.id}',
              child: p.images.isEmpty
                  ? Container(color: AppColors.surface, child: const Icon(Icons.image_outlined, color: AppColors.muted))
                  : CachedNetworkImage(imageUrl: p.images.first, fit: BoxFit.cover),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, color: AppColors.ink)),
              const SizedBox(height: 4),
              Text(naira(p.currentPrice), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              if ((p.oldPrice ?? 0) > p.currentPrice)
                Text(naira(p.oldPrice!), style: const TextStyle(
                    decoration: TextDecoration.lineThrough, color: AppColors.muted, fontSize: 12)),
              if (!p.inStock) const Text('Out of stock', style: TextStyle(color: Colors.red, fontSize: 12)),
            ]),
          ),
        ]),
      ),
    ).animate().fadeIn(delay: (40 * index).ms, duration: 300.ms).slideY(begin: .08, end: 0);
  }
}
