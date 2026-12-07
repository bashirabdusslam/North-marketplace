import 'package:cloud_functions/cloud_functions.dart';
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
            catch (_) { setState(() => msg = 'Sign in failed'); }
            if (auth.currentUser != null) setState(() => msg = 'Signed in. If you are not staff yet, ask the admin.');
          }, child: const Text('Sign in')),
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
