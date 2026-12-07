import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../config.dart';

final auth = FirebaseAuth.instance;

final authStateProvider = StreamProvider<User?>((_) => auth.idTokenChanges());

/// 'admin' | 'manager' | 'rider' | 'customer'
final roleProvider = FutureProvider<String>((ref) async {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return 'customer';
  return roleOf(user);
});

Future<String> roleOf(User user) async {
  if (kHasFunctions) {
    final token = await user.getIdTokenResult(true);
    final r = token.claims?['role'] as String?;
    if (r != null) return r;
  }
  final fs = FirebaseFirestore.instance;
  var d = await fs.doc('staff/${user.uid}').get();
  if (!d.exists && !user.isAnonymous && (user.email ?? '').isNotEmpty) {
    await _acceptInvite(user);
    d = await fs.doc('staff/${user.uid}').get();
  }
  final m = d.data();
  if (m == null || m['active'] == false) return 'customer';
  return (m['role'] as String?) ?? 'customer';
}

/// Customers start anonymous so they can browse and order without a password.
Future<User> ensureSignedIn() async => auth.currentUser ?? (await auth.signInAnonymously()).user!;

Future<void> staffSignIn(String email, String password) =>
    auth.signInWithEmailAndPassword(email: email, password: password);

/// First-time setup without Cloud Functions. Rules allow this only while
/// `settings/admin` does not exist, and both docs must be written together.
Future<void> claimFirstAdminNoFunctions() async {
  final u = auth.currentUser!;
  final db = FirebaseFirestore.instance;
  final b = db.batch();
  b.set(db.doc('staff/${u.uid}'), {'role': 'admin', 'active': true, 'email': u.email ?? '', 'name': u.email ?? 'Admin'});
  b.set(db.doc('settings/admin'), {'uid': u.uid, 'at': FieldValue.serverTimestamp()});
  await b.commit();
}

/// Admin › Staff can invite by email (`staffInvites/{email}`). When that person signs in,
/// their staff doc is created from the invite (allowed by firestore.rules) and the invite is removed.
Future<void> _acceptInvite(User user) async {
  final fs = FirebaseFirestore.instance;
  final email = user.email!.trim().toLowerCase();
  try {
    final inv = await fs.doc('staffInvites/$email').get();
    final m = inv.data();
    if (m == null) return;
    final b = fs.batch();
    b.set(fs.doc('staff/${user.uid}'), {
      'role': m['role'], 'active': true, 'email': email, 'name': (m['name'] ?? email).toString(),
      'phone': (m['phone'] ?? '').toString(), 'invitedBy': m['invitedBy'] ?? '', 'createdAt': FieldValue.serverTimestamp(),
    });
    b.delete(inv.reference);
    await b.commit();
  } catch (_) {/* no invite or not allowed */}
}
