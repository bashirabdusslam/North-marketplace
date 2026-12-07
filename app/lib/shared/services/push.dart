import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

/// Saves this device's FCM token so Cloud Functions can push to it.
/// collection: 'customers' or 'staff'
Future<void> registerPush(String uid, String collection) async {
  final fm = FirebaseMessaging.instance;
  await fm.requestPermission();
  final token = await fm.getToken();
  if (token == null) return;
  await FirebaseFirestore.instance.doc('$collection/$uid')
      .set({'fcmTokens': FieldValue.arrayUnion([token])}, SetOptions(merge: true));
  if (collection == 'customers' && !kIsWeb) await fm.subscribeToTopic('all_customers');
}
