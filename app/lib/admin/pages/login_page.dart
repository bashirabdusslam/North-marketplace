import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../shared/config.dart';
import '../../shared/services/auth.dart';
import '../../shared/theme/app_theme.dart';

class AdminLoginPage extends StatefulWidget {
  const AdminLoginPage({super.key});
  @override
  State<AdminLoginPage> createState() => _S();
}

class _S extends State<AdminLoginPage> {
  final email = TextEditingController(), pass = TextEditingController();
  String? msg;
  bool busy = false, hide = true;

  Future<void> _run(Future<void> Function() f) async {
    setState(() { busy = true; msg = null; });
    try { await f(); } finally { if (mounted) setState(() => busy = false); }
  }

  Future<void> _signIn() => _run(() async {
        try { await staffSignIn(email.text.trim(), pass.text); }
        on FirebaseAuthException catch (e) {
          final c = e.code;
          msg = (c == 'user-not-found' || c == 'invalid-credential' || c == 'invalid-login-credentials')
              ? 'Wrong email or password, or no account yet. Tap "Create account".'
              : 'Sign in failed ($c)';
        } catch (e) { msg = 'Sign in failed ($e)'; }
      });

  Future<void> _create() => _run(() async {
        if (pass.text.length < 6) { msg = 'Password must be at least 6 characters.'; return; }
        try {
          await auth.createUserWithEmailAndPassword(email: email.text.trim(), password: pass.text);
          msg = 'Account created. If you are the owner setting up for the first time, tap "First-time setup".';
        } on FirebaseAuthException catch (e) {
          msg = e.code == 'email-already-in-use'
              ? 'This email already has an account. Check the password and tap Sign in.'
              : 'Could not create account (${e.code})';
        }
      });

  Future<void> _claim() => _run(() async {
        try {
          if (auth.currentUser == null || auth.currentUser!.isAnonymous) { msg = 'Sign in first, then tap this.'; return; }
          if (kHasFunctions) {
            await FirebaseFunctions.instanceFor(region: 'europe-west1').httpsCallable('claimFirstAdmin').call();
            await auth.currentUser?.getIdToken(true);
          } else {
            await claimFirstAdminNoFunctions();
          }
          await auth.currentUser?.getIdToken(true); // triggers a role refresh
          msg = 'You are now the admin. If the dashboard does not open, reload the page.';
        } catch (e) { msg = 'Not allowed (an admin already exists).'; }
      });

  @override
  Widget build(BuildContext context) {
    final u = auth.currentUser;
    final signedIn = u != null && !u.isAnonymous;
    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(child: Center(child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420), child: Card(child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(child: Container(width: 56, height: 56, alignment: Alignment.center,
                decoration: BoxDecoration(color: AppColors.orange, borderRadius: BorderRadius.circular(16)),
                child: const Text('N', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 28)))),
            const SizedBox(height: 14),
            const Text('North Marketplace Admin', textAlign: TextAlign.center, style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            const Text('Staff sign in', textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted)),
            const SizedBox(height: 22),
            if (signedIn) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: AppColors.orange.withValues(alpha: .08), borderRadius: BorderRadius.circular(12)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Signed in as ${u.email}', style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  const Text('This account has no admin access yet. Send your user ID to the admin:'),
                  Row(children: [
                    Expanded(child: SelectableText(u.uid, style: const TextStyle(fontSize: 12.5))),
                    IconButton(icon: const Icon(Icons.copy, size: 18), onPressed: () => Clipboard.setData(ClipboardData(text: u.uid))),
                  ]),
                ]),
              ),
              const SizedBox(height: 12),
              OutlinedButton(onPressed: () async { await auth.signOut(); setState(() {}); }, child: const Text('Sign out')),
            ] else ...[
              TextField(controller: email, keyboardType: TextInputType.emailAddress, autofillHints: const [AutofillHints.email],
                  decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.mail_outline))),
              const SizedBox(height: 12),
              TextField(controller: pass, obscureText: hide, onSubmitted: (_) => _signIn(),
                  decoration: InputDecoration(labelText: 'Password', prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(icon: Icon(hide ? Icons.visibility : Icons.visibility_off),
                          onPressed: () => setState(() => hide = !hide)))),
              const SizedBox(height: 18),
              FilledButton(onPressed: busy ? null : _signIn,
                  child: busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                      : const Text('Sign in')),
              const SizedBox(height: 8),
              OutlinedButton(onPressed: busy ? null : _create, child: const Text('Create account')),
            ],
            if (msg != null) Padding(padding: const EdgeInsets.only(top: 12),
                child: Text(msg!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.orangeDark))),
            const SizedBox(height: 8),
            TextButton(onPressed: busy ? null : _claim, child: const Text('First-time setup: make me admin')),
          ]),
        ))),
      ))),
    );
  }
}
