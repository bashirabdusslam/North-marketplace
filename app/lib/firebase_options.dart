// Firebase config for project north-marketplace-31c5e (written from Firebase console values).
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      default:
        throw UnsupportedError('Run `flutterfire configure` to add iOS options.');
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyABzpP6yDaoo5IkgQgLBkxTmYw6wc1qiMU',
    appId: '1:618543243089:android:4ad2a69db74e5709c8bd70',
    messagingSenderId: '618543243089',
    projectId: 'north-marketplace-31c5e',
    storageBucket: 'north-marketplace-31c5e.firebasestorage.app',
  );

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyB9SqRV3O1x33URP2-HzKtJjn-nhGl_7RQ',
    appId: '1:618543243089:web:b7c558e664086997c8bd70',
    messagingSenderId: '618543243089',
    projectId: 'north-marketplace-31c5e',
    authDomain: 'north-marketplace-31c5e.firebaseapp.com',
    storageBucket: 'north-marketplace-31c5e.firebasestorage.app',
  );
}
