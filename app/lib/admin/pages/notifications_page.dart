import 'package:flutter/material.dart';
import '../../shared/theme/app_theme.dart';
import '../widgets.dart';

class NotificationsPage extends StatelessWidget {
  const NotificationsPage({super.key});
  @override
  Widget build(BuildContext context) => const AdminPage(children: [
        SectionCard(title: 'Push notifications', subtitle: 'Needs the Firebase Blaze plan', children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.info_outline, color: AppColors.info),
            SizedBox(width: 10),
            Expanded(child: Text(
                'Sending pushes to customers' "'" ' phones needs Cloud Functions, which only run on the Blaze (pay-as-you-go) plan. '
                'The shop runs on the free Spark plan for now.\n\n'
                'Until then: share products on WhatsApp from the app, and add home-screen banners in Promotions.')),
          ]),
        ]),
      ]);
}
