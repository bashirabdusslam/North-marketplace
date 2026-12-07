import 'package:cloud_firestore/cloud_firestore.dart';

class Category {
  final String id, name, iconName;
  final int order;
  final bool hidden;
  Category({required this.id, required this.name, this.iconName = 'category', this.order = 0, this.hidden = false});

  factory Category.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data()!;
    return Category(id: d.id, name: m['name'] ?? '', iconName: m['iconName'] ?? 'category',
        order: (m['order'] ?? 0) as int, hidden: m['hidden'] ?? false);
  }
  Map<String, dynamic> toMap() => {'name': name, 'iconName': iconName, 'order': order, 'hidden': hidden};
}
