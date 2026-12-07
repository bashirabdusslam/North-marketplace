import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens Paystack checkout (card, bank transfer, USSD) for an order.
/// Waits until the server has verified the order's prices first.
Future<void> payWithPaystack(String orderId, {String? email}) async {
  final ref = FirebaseFirestore.instance.doc('orders/$orderId');
  await ref.snapshots().firstWhere((d) => d.data()?['priceVerified'] == true || d.data()?['status'] == 'cancelled')
      .timeout(const Duration(seconds: 30));
  final res = await FirebaseFunctions.instanceFor(region: 'europe-west1')
      .httpsCallable('paystackInit').call({'orderId': orderId, if (email != null && email.isNotEmpty) 'email': email});
  final url = (res.data as Map)['url'] as String;
  await launchUrl(Uri.parse(url), mode: LaunchMode.inAppBrowserView);
}
