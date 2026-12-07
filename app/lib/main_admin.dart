// North Marketplace — Admin web.  Run: flutter run -d chrome -t lib/main_admin.dart
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'firebase_options.dart';
import 'shared/services/auth.dart';
import 'shared/theme/app_theme.dart';
import 'admin/admin_shell.dart';
import 'admin/pages/login_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const ProviderScope(child: AdminApp()));
}

class AdminApp extends ConsumerWidget {
  const AdminApp({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).value;
    final role = ref.watch(roleProvider).value;
    final isStaff = user != null && !user.isAnonymous && (role == 'admin' || role == 'manager');
    return MaterialApp(
      title: 'North Marketplace Admin',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: isStaff ? AdminShell(role: role!) : const AdminLoginPage(),
    );
  }
}
