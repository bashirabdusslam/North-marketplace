# North Marketplace

Flutter app (Android + iPhone) · Admin web (Flutter Web) · Firebase backend.
Read `PLAN.md` for architecture, data model, rules and screens.

```
north-marketplace/
  PLAN.md                 build plan
  app/                    Flutter project (package: com.northmarketplace.app)
    lib/main.dart         customer + rider app (mobile)
    lib/main_admin.dart   admin web
    lib/shared/           models, services, theme, widgets
    lib/customer/         customer screens
    lib/rider/            rider screens
    lib/admin/            admin pages
  firebase/
    firebase.json, .firebaserc
    firestore.rules, storage.rules, firestore.indexes.json
    functions/            Cloud Functions (Node 20)
    seed/seed.js          starter categories + settings
```

## First run (after Firebase project + tools are ready)
```bash
cd app
flutter create . --org com.northmarketplace --project-name north_marketplace --platforms android,ios,web
flutter pub get
dart pub global activate flutterfire_cli
flutterfire configure --project=north-marketplace-31c5e   # creates lib/firebase_options.dart
flutter run                                   # customer app on phone/emulator
flutter run -d chrome -t lib/main_admin.dart  # admin web

cd ../firebase
npm install -g firebase-tools && firebase login
firebase use north-marketplace-31c5e
cd functions && npm install && cd ..
firebase deploy --only firestore,storage,functions
```
Then in the admin web: create your email account (Firebase console › Authentication › Add user),
sign in, tap **First-time setup: make me admin**, reload.

Android applicationId: set to `com.northmarketplace.app` in `android/app/build.gradle` after `flutter create`.


## Free (Spark) mode — current setup

`app/lib/shared/config.dart` has `kHasFunctions = false`. In this mode:
- No Cloud Functions, no Firebase Storage, no card needed.
- Deploy only: `firebase deploy --only firestore,hosting`
- Product photos go to Cloudinary (free). Make an account at cloudinary.com, then Settings › Upload › Upload presets › Add preset, Signing mode **Unsigned**. Put the cloud name and preset name in Admin › Settings.
- First admin: create your email user in Firebase Console › Authentication › Users › Add user, sign in to the admin web, tap **First-time setup: make me admin**. Works once only.
- Then Admin › Settings › **Add starter data** (categories + delivery fees).
- Staff: add a doc in `staff/{uid}` with `role` (admin | manager | rider), `name`, `active: true` (Staff page coming).
- Orders get a code like `NM-261207-4821`. Assigning a rider takes stock off; cancelling puts it back. The board shows ⚠ if an order price differs from today's price.
- Payment: pay on delivery only. Paystack and push notifications switch on later with Blaze: set `kHasFunctions = true` and `firebase deploy --only firestore,storage,functions`.
