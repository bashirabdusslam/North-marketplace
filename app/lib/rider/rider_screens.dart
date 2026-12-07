import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../shared/models/order.dart';
import '../shared/money.dart';
import '../shared/services/auth.dart';
import '../shared/services/push.dart';
import '../shared/services/repo.dart';

class StaffLoginScreen extends StatefulWidget {
  const StaffLoginScreen({super.key});
  @override
  State<StaffLoginScreen> createState() => _L();
}

class _L extends State<StaffLoginScreen> {
  final email = TextEditingController(), pass = TextEditingController();
  String? error;
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Staff sign in')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          TextField(controller: email, decoration: const InputDecoration(labelText: 'Email')),
          const SizedBox(height: 12),
          TextField(controller: pass, obscureText: true, decoration: const InputDecoration(labelText: 'Password')),
          if (error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(error!, style: const TextStyle(color: Colors.red))),
          const SizedBox(height: 20),
          FilledButton(onPressed: () async {
            try {
              await staffSignIn(email.text.trim(), pass.text);
              final role = await roleOf(auth.currentUser!);
              if (role == 'customer') { setState(() => error = 'This account is not staff yet. Ask the admin.'); return; }
              await registerPush(auth.currentUser!.uid, 'staff');
              if (context.mounted) context.go('/rider');
            } catch (e) { setState(() => error = 'Sign in failed'); }
          }, child: const Text('Sign in')),
        ]),
      );
}

class RiderDeliveriesScreen extends ConsumerWidget {
  const RiderDeliveriesScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = auth.currentUser!.uid;
    return Scaffold(
      appBar: AppBar(title: const Text('My deliveries'), actions: [
        IconButton(icon: const Icon(Icons.logout), onPressed: () async {
          await auth.signOut(); await ensureSignedIn(); if (context.mounted) context.go('/');
        }),
      ]),
      body: StreamBuilder<List<ShopOrder>>(
        stream: ref.watch(repoProvider).riderOrders(uid),
        builder: (_, s) {
          final list = (s.data ?? []).where((o) => o.status != OrderStatus.deliveredPaid).toList();
          if (list.isEmpty) return const Center(child: Text('No deliveries assigned'));
          return ListView(children: list.map((o) => ListTile(
            title: Text('#${o.ref} · ${o.customerName}'),
            subtitle: Text('${o.area} · ${o.status.label}'),
            trailing: Text(o.paidOnline ? 'PAID' : naira(o.total), style: const TextStyle(fontWeight: FontWeight.w700)),
            onTap: () => context.push('/rider/${o.id}'),
          )).toList());
        },
      ),
    );
  }
}

class RiderOrderScreen extends ConsumerWidget {
  final String orderId;
  const RiderOrderScreen({super.key, required this.orderId});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return StreamBuilder(
      stream: db.doc('orders/$orderId').snapshots().map(ShopOrder.fromDoc),
      builder: (context, s) {
        if (!s.hasData) return const Scaffold(body: Center(child: CircularProgressIndicator()));
        final o = s.data!;
        final next = o.status.next;
        return Scaffold(
          appBar: AppBar(title: Text('Order #${o.ref}')),
          body: ListView(padding: const EdgeInsets.all(16), children: [
            ListTile(leading: const Icon(Icons.person), title: Text(o.customerName), subtitle: Text(o.phone),
                trailing: IconButton.filled(icon: const Icon(Icons.call),
                    onPressed: () => launchUrl(Uri.parse('tel:${o.phone}')))),
            ListTile(leading: const Icon(Icons.place), title: Text(o.address),
                subtitle: Text('${o.area}${o.landmark.isEmpty ? '' : ' · ${o.landmark}'}')),
            const Divider(),
            ...o.items.map((it) => ListTile(dense: true, title: Text('${it.qty}× ${it.name}'), trailing: Text(naira(it.lineTotal)))),
            const Divider(),
            ListTile(title: Text(o.paidOnline ? 'Already paid online' : 'Collect from customer'),
                subtitle: Text(o.paidOnline ? 'Paystack · collect nothing' : (o.paymentMethod == 'transfer' ? 'Bank transfer' : 'Cash')),
                trailing: Text(naira(o.toCollect), style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800,
                    color: o.paidOnline ? Colors.green : null))),
          ]),
          bottomNavigationBar: next == null ? null : SafeArea(child: Padding(
            padding: const EdgeInsets.all(12),
            child: FilledButton(onPressed: () => ref.read(repoProvider).setStatus(o.id, next),
                child: Text('Mark: ${next.label}')),
          )),
        );
      },
    );
  }
}
