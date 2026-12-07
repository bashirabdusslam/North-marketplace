import 'package:cloud_firestore/cloud_firestore.dart';
import '../money.dart';

/// Home-screen banner slide. `link` is an app route: '/c/<categoryId>?name=..' or '/p/<productId>' or ''.
class Promotion {
  final String id, title, subtitle, imageUrl, link, linkLabel;
  final bool active;
  final int order;
  Promotion({this.id = '', this.title = '', this.subtitle = '', this.imageUrl = '', this.link = '', this.linkLabel = '',
      this.active = true, this.order = 0});
  factory Promotion.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? {};
    return Promotion(id: d.id, title: (m['title'] ?? '').toString(), subtitle: (m['subtitle'] ?? '').toString(),
        imageUrl: (m['imageUrl'] ?? '').toString(), link: (m['link'] ?? '').toString(),
        linkLabel: (m['linkLabel'] ?? '').toString(), active: m['active'] == true, order: asInt(m['order']));
  }
  Map<String, dynamic> toMap() => {'type': 'banner', 'title': title, 'subtitle': subtitle, 'imageUrl': imageUrl,
        'link': link, 'linkLabel': linkLabel, 'active': active, 'order': order};
}
