import 'package:cloud_firestore/cloud_firestore.dart';

class Product {
  final String id, name, description, categoryId;
  final int price; // selling price in Naira
  final int? oldPrice;
  final List<String> images;
  final int stock;
  final bool featured, hidden;
  final int? flashPrice;
  final DateTime? flashEndsAt;

  Product({required this.id, required this.name, this.description = '', required this.categoryId,
      required this.price, this.oldPrice, this.images = const [], this.stock = 0,
      this.featured = false, this.hidden = false, this.flashPrice, this.flashEndsAt});

  bool get onFlashSale => flashPrice != null && flashEndsAt != null && flashEndsAt!.isAfter(DateTime.now());
  int get currentPrice => onFlashSale ? flashPrice! : price;
  bool get inStock => stock > 0;

  factory Product.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data()!;
    final flash = m['flashSale'] as Map<String, dynamic>?;
    return Product(
      id: d.id, name: m['name'] ?? '', description: m['description'] ?? '',
      categoryId: m['categoryId'] ?? '', price: (m['price'] ?? 0) as int, oldPrice: m['oldPrice'] as int?,
      images: List<String>.from(m['images'] ?? []), stock: (m['stock'] ?? 0) as int,
      featured: m['featured'] ?? false, hidden: m['hidden'] ?? false,
      flashPrice: flash?['price'] as int?, flashEndsAt: (flash?['endsAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap() => {
        'name': name, 'description': description, 'categoryId': categoryId, 'price': price,
        'oldPrice': oldPrice, 'images': images, 'stock': stock, 'featured': featured, 'hidden': hidden,
        'searchKeywords': keywords(name),
        if (flashPrice != null) 'flashSale': {'price': flashPrice, 'endsAt': Timestamp.fromDate(flashEndsAt!)},
        'updatedAt': FieldValue.serverTimestamp(),
      };

  static List<String> keywords(String name) {
    final words = name.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    final out = <String>{};
    for (final w in words) {
      for (var i = 2; i <= w.length; i++) { out.add(w.substring(0, i)); }
    }
    return out.toList();
  }
}

/// Admin-only data, stored in `productPrivate/{productId}`.
class ProductPrivate {
  final int costPrice;
  final String supplierId, supplierShop, supplierPhone, marketLocation;
  ProductPrivate({required this.costPrice, this.supplierId = '', this.supplierShop = '',
      this.supplierPhone = '', this.marketLocation = ''});

  int margin(int sellingPrice) => sellingPrice - costPrice;
  double marginPercent(int sellingPrice) => sellingPrice == 0 ? 0 : (sellingPrice - costPrice) / sellingPrice * 100;

  factory ProductPrivate.fromMap(Map<String, dynamic> m) => ProductPrivate(
      costPrice: (m['costPrice'] ?? 0) as int, supplierId: m['supplierId'] ?? '',
      supplierShop: m['supplierShop'] ?? '', supplierPhone: m['supplierPhone'] ?? '',
      marketLocation: m['marketLocation'] ?? '');
  Map<String, dynamic> toMap(int sellingPrice) => {
        'costPrice': costPrice, 'supplierId': supplierId, 'supplierShop': supplierShop,
        'supplierPhone': supplierPhone, 'marketLocation': marketLocation, 'margin': margin(sellingPrice)};
}
