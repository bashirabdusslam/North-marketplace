import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../shared/models/order.dart';
import '../../shared/models/store_settings.dart';
import '../../shared/money.dart';
import '../../shared/services/auth.dart';
import '../../shared/services/cart.dart';
import '../../shared/services/repo.dart';
import '../../shared/services/paystack.dart';
import '../../shared/config.dart';

class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({super.key});
  @override
  ConsumerState<CheckoutScreen> createState() => _S();
}

class _S extends ConsumerState<CheckoutScreen> {
  final _form = GlobalKey<FormState>();
  final name = TextEditingController(), phone = TextEditingController(),
      address = TextEditingController(), landmark = TextEditingController();
  String? area;
  String payment = 'cash';
  bool busy = false;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) => setState(() {
          name.text = p.getString('name') ?? '';
          phone.text = p.getString('phone') ?? '';
          address.text = p.getString('address') ?? '';
          landmark.text = p.getString('landmark') ?? '';
          area = p.getString('area');
        }));
  }

  Future<void> _place(StoreSettings st, int subtotal) async {
    if (!_form.currentState!.validate() || area == null) return;
    setState(() => busy = true);
    final user = await ensureSignedIn();
    final fee = st.deliveryFees[area] ?? 0;
    final items = ref.read(cartProvider).values.toList();
    final order = ShopOrder(
      id: '', customerId: user.uid, customerName: name.text.trim(), phone: phone.text.trim(),
      area: area!, address: address.text.trim(), landmark: landmark.text.trim(), paymentMethod: payment, orderCode: Repo.newOrderCode(),
      items: items, subtotal: subtotal, deliveryFee: fee, total: subtotal + fee);
    final orderId = await ref.read(repoProvider).placeOrder(order);
    final p = await SharedPreferences.getInstance();
    await p.setString('name', name.text); await p.setString('phone', phone.text);
    await p.setString('address', address.text); await p.setString('landmark', landmark.text);
    await p.setString('area', area!);
    ref.read(cartProvider.notifier).clear();
    if (!mounted) return;
    if (payment == 'paystack') {
      try { await payWithPaystack(orderId); }
      catch (_) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Could not open payment. You can pay from My orders, or on delivery.'))); }
      if (mounted) context.go('/orders');
      return;
    }
    showDialog(context: context, barrierDismissible: false, builder: (_) => AlertDialog(
      icon: const Icon(Icons.check_circle, color: Colors.green, size: 48),
      title: const Text('Order placed!'),
      content: Text('Order ${order.orderCode}. We will call you shortly. Pay when your items arrive.'),
      actions: [FilledButton(onPressed: () => context.go('/orders'), child: const Text('Track order'))],
    ));
  }

  @override
  Widget build(BuildContext context) {
    final subtotal = ref.watch(cartProvider).values.fold<int>(0, (s, e) => s + e.lineTotal);
    return StreamBuilder<StoreSettings>(
      stream: ref.watch(repoProvider).settings(),
      builder: (context, s) {
        final st = s.data ?? StoreSettings();
        final fee = st.deliveryFees[area] ?? 0;
        return Scaffold(
          appBar: AppBar(title: const Text('Checkout')),
          body: Form(
            key: _form,
            child: ListView(padding: const EdgeInsets.all(16), children: [
              TextFormField(controller: name, decoration: const InputDecoration(labelText: 'Full name'),
                  validator: (v) => (v ?? '').trim().length < 2 ? 'Enter your name' : null),
              const SizedBox(height: 12),
              TextFormField(controller: phone, keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Phone number (e.g. 0803…)'),
                  validator: (v) => RegExp(r'^(\+?234|0)[789][01]\d{8}$').hasMatch((v ?? '').replaceAll(' ', ''))
                      ? null : 'Enter a valid Nigerian number'),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: st.deliveryFees.containsKey(area) ? area : null,
                decoration: const InputDecoration(labelText: 'Area in Kano'),
                items: st.deliveryFees.entries.map((e) =>
                    DropdownMenuItem(value: e.key, child: Text('${e.key} · ${naira(e.value)}'))).toList(),
                onChanged: (v) => setState(() => area = v),
                validator: (v) => v == null ? 'Choose your area' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(controller: address, decoration: const InputDecoration(labelText: 'Address'),
                  validator: (v) => (v ?? '').trim().isEmpty ? 'Enter your address' : null),
              const SizedBox(height: 12),
              TextFormField(controller: landmark, decoration: const InputDecoration(labelText: 'Landmark (optional)')),
              const SizedBox(height: 20),
              const Text('How do you want to pay?', style: TextStyle(fontWeight: FontWeight.w600)),
              if (kHasFunctions && st.paystackEnabled)
                RadioListTile(value: 'paystack', groupValue: payment,
                    title: const Text('Pay now with Paystack'),
                    subtitle: const Text('Card, bank transfer or USSD'),
                    onChanged: (v) => setState(() => payment = v!)),
              RadioListTile(value: 'cash', groupValue: payment, title: const Text('Pay on delivery: cash'),
                  onChanged: (v) => setState(() => payment = v!)),
              RadioListTile(value: 'transfer', groupValue: payment, title: const Text('Pay on delivery: transfer'),
                  onChanged: (v) => setState(() => payment = v!)),
              const Divider(),
              _row('Subtotal', naira(subtotal)),
              _row('Delivery', naira(fee)),
              _row('Total', naira(subtotal + fee), bold: true),
            ]),
          ),
          bottomNavigationBar: SafeArea(child: Padding(
            padding: const EdgeInsets.all(12),
            child: FilledButton(
              onPressed: busy || subtotal == 0 ? null : () => _place(st, subtotal),
              child: busy ? const CircularProgressIndicator() : Text(payment == 'paystack' ? 'Pay ${naira(subtotal + fee)}' : 'Place order · ${naira(subtotal + fee)}')),
          )),
        );
      },
    );
  }

  Widget _row(String a, String b, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(a), Text(b, style: TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.normal)),
        ]));
}
