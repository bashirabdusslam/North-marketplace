import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/product.dart';
import '../money.dart';

Future<void> shareProduct(Product p) => Share.share(
    '${p.name} — ${naira(p.currentPrice)}\nPay on delivery in Kano. Order on North Marketplace:\nhttps://northmarketplace.app/p/${p.id}');

Future<void> askOnWhatsApp(String number, String text) async {
  final clean = number.replaceAll(RegExp(r'[^0-9]'), '');
  await launchUrl(Uri.parse('https://wa.me/$clean?text=${Uri.encodeComponent(text)}'),
      mode: LaunchMode.externalApplication);
}
