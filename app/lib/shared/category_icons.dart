import 'package:flutter/material.dart';

/// Icons staff can pick for a category. Stored by name in `categories/{id}.iconName`.
const Map<String, IconData> kCategoryIcons = {
  'category': Icons.category_outlined,
  'content_cut': Icons.content_cut,
  'checkroom': Icons.checkroom,
  'auto_awesome': Icons.auto_awesome,
  'linear_scale': Icons.linear_scale,
  'kitchen': Icons.kitchen_outlined,
  'soup_kitchen': Icons.soup_kitchen_outlined,
  'blender': Icons.blender_outlined,
  'restaurant': Icons.restaurant,
  'local_drink': Icons.local_drink_outlined,
  'phone_android': Icons.phone_android,
  'headphones': Icons.headphones,
  'tv': Icons.tv,
  'chair': Icons.chair_outlined,
  'bed': Icons.bed_outlined,
  'shopping_bag': Icons.shopping_bag_outlined,
  'diamond': Icons.diamond_outlined,
  'watch': Icons.watch_outlined,
  'spa': Icons.spa_outlined,
  'child_care': Icons.child_care,
  'sports_soccer': Icons.sports_soccer,
  'local_grocery_store': Icons.local_grocery_store_outlined,
  'cleaning_services': Icons.cleaning_services_outlined,
  'lightbulb': Icons.lightbulb_outline,
  'build': Icons.build_outlined,
  'school': Icons.school_outlined,
  'pets': Icons.pets,
  'face': Icons.face_retouching_natural,
};

IconData categoryIcon(String name) => kCategoryIcons[name] ?? Icons.category_outlined;
