import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Network image with a soft placeholder. Uses Image.network on web (no cache plugin needed).
class NetImage extends StatelessWidget {
  final String url;
  final BoxFit fit;
  final double? width, height;
  final IconData placeholderIcon;
  const NetImage(this.url, {super.key, this.fit = BoxFit.cover, this.width, this.height, this.placeholderIcon = Icons.image_outlined});

  @override
  Widget build(BuildContext context) {
    final ph = Container(width: width, height: height, color: AppColors.surface, alignment: Alignment.center,
        child: Icon(placeholderIcon, color: AppColors.muted));
    if (url.isEmpty) return ph;
    if (kIsWeb) {
      return Image.network(url, fit: fit, width: width, height: height,
          errorBuilder: (_, __, ___) => ph,
          loadingBuilder: (_, child, p) => p == null ? child : ph);
    }
    return CachedNetworkImage(imageUrl: url, fit: fit, width: width, height: height,
        placeholder: (_, __) => ph, errorWidget: (_, __, ___) => ph);
  }
}
