import 'package:cloud_firestore/cloud_firestore.dart';
import '../money.dart';

class Category {
  final String id, name, iconName, imageUrl;
  final int order;
  final bool hidden;
  Category({required this.id, required this.name, this.iconName = 'category', this.imageUrl = '', this.order = 0, this.hidden = false});

  factory Category.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? {};
    return Category(id: d.id, name: (m['name'] ?? '').toString(), iconName: (m['iconName'] ?? 'category').toString(),
        imageUrl: (m['imageUrl'] ?? '').toString(), order: asInt(m['order']), hidden: m['hidden'] == true);
  }
  Map<String, dynamic> toMap() => {'name': name, 'iconName': iconName, 'imageUrl': imageUrl, 'order': order, 'hidden': hidden};
}
