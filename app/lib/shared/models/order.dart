import 'package:cloud_firestore/cloud_firestore.dart';
import '../money.dart';

enum OrderStatus { newOrder, pickedUp, outForDelivery, deliveredPaid, cancelled }

extension OrderStatusX on OrderStatus {
  String get key => const {
        OrderStatus.newOrder: 'new', OrderStatus.pickedUp: 'picked_up',
        OrderStatus.outForDelivery: 'out_for_delivery', OrderStatus.deliveredPaid: 'delivered_paid',
        OrderStatus.cancelled: 'cancelled'}[this]!;
  String get label => const {
        OrderStatus.newOrder: 'New', OrderStatus.pickedUp: 'Picked up',
        OrderStatus.outForDelivery: 'Out for delivery', OrderStatus.deliveredPaid: 'Delivered & paid',
        OrderStatus.cancelled: 'Cancelled'}[this]!;
  OrderStatus? get next => switch (this) {
        OrderStatus.newOrder => OrderStatus.pickedUp,
        OrderStatus.pickedUp => OrderStatus.outForDelivery,
        OrderStatus.outForDelivery => OrderStatus.deliveredPaid,
        _ => null,
      };
  static OrderStatus parse(String s) => OrderStatus.values.firstWhere((e) => e.key == s, orElse: () => OrderStatus.newOrder);
}

class OrderItem {
  final String productId, name, image;
  final int price, qty;
  OrderItem({required this.productId, required this.name, this.image = '', required this.price, required this.qty});
  int get lineTotal => price * qty;
  factory OrderItem.fromMap(Map<String, dynamic> m) => OrderItem(
      productId: (m['productId'] ?? '').toString(), name: m['name'] ?? '', image: m['image'] ?? '',
      price: asInt(m['price']), qty: asInt(m['qty'], 1));
  Map<String, dynamic> toMap() => {'productId': productId, 'name': name, 'image': image, 'price': price, 'qty': qty};
}

class ShopOrder {
  final String id, customerId, customerName, phone, area, address, landmark, paymentMethod;
  final int? orderNo;
  final String orderCode; // e.g. NM-261207-4821 (made on the phone; works without Functions)
  final bool stockApplied;
  /// Number to show people: server number on Blaze, else the code.
  String get ref => orderNo != null ? '$orderNo' : (orderCode.isEmpty ? id.substring(0, 6).toUpperCase() : orderCode);
  final List<OrderItem> items;
  final int subtotal, deliveryFee, total;
  final OrderStatus status;
  final String? riderId, riderName;
  final DateTime? createdAt;
  final String paymentStatus; // unpaid | paid
  final bool priceVerified;
  bool get paidOnline => paymentStatus == 'paid';
  /// What the rider must collect at the door.
  int get toCollect => paidOnline ? 0 : total;

  ShopOrder({required this.id, required this.customerId, required this.customerName, required this.phone,
      required this.area, required this.address, this.landmark = '', this.paymentMethod = 'cash',
      this.orderNo, this.orderCode = '', this.stockApplied = false, required this.items, required this.subtotal, this.deliveryFee = 0, required this.total,
      this.status = OrderStatus.newOrder, this.riderId, this.riderName, this.createdAt,
      this.paymentStatus = 'unpaid', this.priceVerified = false});

  factory ShopOrder.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? {};
    return ShopOrder(
      id: d.id, customerId: (m['customerId'] ?? '').toString(), customerName: m['customerName'] ?? '', phone: m['phone'] ?? '',
      area: m['area'] ?? '', address: m['address'] ?? '', landmark: m['landmark'] ?? '',
      paymentMethod: m['paymentMethod'] ?? 'cash', orderNo: m['orderNo'] == null ? null : asInt(m['orderNo']), orderCode: m['orderCode'] ?? '', stockApplied: m['stockApplied'] ?? false,
      items: (m['items'] as List? ?? []).map((e) => OrderItem.fromMap(Map<String, dynamic>.from(e))).toList(),
      subtotal: asInt(m['subtotal']), deliveryFee: asInt(m['deliveryFee']),
      total: asInt(m['total']), status: OrderStatusX.parse(m['status'] ?? 'new'),
      riderId: m['riderId'], riderName: m['riderName'], createdAt: (m['createdAt'] as Timestamp?)?.toDate(),
      paymentStatus: m['paymentStatus'] ?? 'unpaid', priceVerified: m['priceVerified'] ?? false,
    );
  }

  /// What the customer app writes. Prices are re-checked server-side by `onOrderCreate`.
  Map<String, dynamic> toCreateMap() => {
        'customerId': customerId, 'customerName': customerName, 'phone': phone, 'area': area,
        'address': address, 'landmark': landmark, 'paymentMethod': paymentMethod,
        'items': items.map((e) => e.toMap()).toList(), 'subtotal': subtotal, 'deliveryFee': deliveryFee,
        'total': total, 'orderCode': orderCode, 'status': 'new', 'createdAt': FieldValue.serverTimestamp(),
      };
}
