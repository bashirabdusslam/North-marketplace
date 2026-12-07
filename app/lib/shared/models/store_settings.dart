class StoreSettings {
  final String storeName, whatsappNumber;
  final bool payOnDelivery;
  final Map<String, int> deliveryFees; // area -> Naira
  final bool paystackEnabled;
  final String paystackMode, paystackKeyLast4; // set by Cloud Function only
  StoreSettings({this.storeName = 'North Marketplace', this.whatsappNumber = '', this.payOnDelivery = true,
      this.deliveryFees = const {}, this.paystackEnabled = false, this.paystackMode = '', this.paystackKeyLast4 = ''});
  factory StoreSettings.fromMap(Map<String, dynamic>? m) => m == null
      ? StoreSettings()
      : StoreSettings(
          storeName: m['storeName'] ?? 'North Marketplace', whatsappNumber: m['whatsappNumber'] ?? '',
          payOnDelivery: m['payOnDelivery'] ?? true,
          deliveryFees: Map<String, int>.from(m['deliveryFees'] ?? {}),
          paystackEnabled: m['paystackEnabled'] ?? false, paystackMode: m['paystackMode'] ?? '',
          paystackKeyLast4: m['paystackKeyLast4'] ?? '');
  Map<String, dynamic> toMap() => {'storeName': storeName, 'whatsappNumber': whatsappNumber,
        'payOnDelivery': payOnDelivery, 'deliveryFees': deliveryFees, 'currency': 'NGN'};
}
