import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../shared/services/auth.dart';
import '../../shared/config.dart';

class AdminLoginPage extends StatefulWidget {
  const AdminLoginPage({super.key});
  @override
  State<AdminLoginPage> createState() => _S();
}

class _S extends State<AdminLoginPage> {
  final email = TextEditingController(), pass = TextEditingController();
  String? msg;
  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(child: SizedBox(width: 380, child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('North Marketplace Admin', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          const SizedBox(height: 24),
          TextField(controller: email, decoration: const InputDecoration(labelText: 'Email')),
          const SizedBox(height: 12),
          TextField(controller: pass, obscureText: true, decoration: const InputDecoration(labelText: 'Password')),
          if (msg != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(msg!)),
          const SizedBox(height: 20),
          FilledButton(onPressed: () async {
            try { await staffSignIn(email.text.trim(), pass.text); }
            on FirebaseAuthException catch (e) {
              final c = e.code;
              setState(() => msg = (c == 'user-not-found' || c == 'invalid-credential' || c == 'invalid-login-credentials')
                  ? 'Wrong email or password, or no account yet. Tap "Create account" below.'
                  : 'Sign in failed ($c)');
            } catch (e) { setState(() => msg = 'Sign in failed ($e)'); }
            if (auth.currentUser != null) setState(() => msg = 'Signed in. If you are not staff yet, ask the admin.');
          }, child: const Text('Sign in')),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: () async {
            if (pass.text.length < 6) { setState(() => msg = 'Password must be at least 6 characters.'); return; }
            try {
              await auth.createUserWithEmailAndPassword(email: email.text.trim(), password: pass.text);
              setState(() => msg = 'Account created and signed in. Now tap "First-time setup: make me admin".');
            } on FirebaseAuthException catch (e) {
              setState(() => msg = e.code == 'email-already-in-use'
                  ? 'This email already has an account. Check the password and tap Sign in.'
                  : 'Could not create account (${e.code})');
            }
          }, child: const Text('Create account')),
          const SizedBox(height: 8),
          // Shown for first-time setup only. The function refuses once an admin exists.
          TextButton(onPressed: () async {
            try {
              if (auth.currentUser == null) { setState(() => msg = 'Sign in first, then tap this.'); return; }
              if (kHasFunctions) {
                await FirebaseFunctions.instanceFor(region: 'europe-west1').httpsCallable('claimFirstAdmin').call();
                await auth.currentUser?.getIdToken(true);
              } else {
                await claimFirstAdminNoFunctions();
              }
              setState(() => msg = 'You are now the admin. Reload the page.');
            } catch (e) { setState(() => msg = 'Not allowed (an admin already exists?)'); }
          }, child: const Text('First-time setup: make me admin')),
        ]))),
      );
}
