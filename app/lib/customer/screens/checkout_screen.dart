import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../shared/config.dart';
import '../../shared/models/order.dart';
import '../../shared/models/store_settings.dart';
import '../../shared/money.dart';
import '../../shared/services/auth.dart';
import '../../shared/services/cart.dart';
import '../../shared/services/paystack.dart';
import '../../shared/services/repo.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/widgets/empty_state.dart';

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
  late final settings = ref.read(repoProvider).settings();

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (!mounted) return;
      setState(() {
        name.text = p.getString('name') ?? '';
        phone.text = p.getString('phone') ?? '';
        address.text = p.getString('address') ?? '';
        landmark.text = p.getString('landmark') ?? '';
        area = p.getString('area');
      });
    });
  }

  Future<void> _place(StoreSettings st, int subtotal) async {
    if (!_form.currentState!.validate() || area == null) return;
    setState(() => busy = true);
    try {
      final user = await ensureSignedIn();
      final fee = st.deliveryFees[area] ?? 0;
      final items = ref.read(cartProvider).values.toList();
      final order = ShopOrder(
        id: '', customerId: user.uid, customerName: name.text.trim(), phone: phone.text.replaceAll(' ', '').trim(),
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
        try { await payWithPaystack(orderId); } catch (_) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                content: Text('Could not open payment. You can pay from My orders, or on delivery.')));
          }
        }
        if (mounted) context.go('/orders');
        return;
      }
      await showDialog(context: context, barrierDismissible: false, builder: (c) => AlertDialog(
        icon: const Icon(Icons.check_circle, color: AppColors.success, size: 56),
        title: const Text('Order placed!'),
        content: Text('Your order number is ${order.orderCode}.\n\nWe will call you on ${order.phone} to confirm. '
            'Pay ${naira(order.total)} when your items arrive.', textAlign: TextAlign.center),
        actions: [
          FilledButton(onPressed: () { Navigator.pop(c); context.go('/orders'); }, child: const Text('Track my order')),
        ],
      ));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not place order. Check your internet and try again. ($e)')));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = ref.watch(cartProvider).values.toList();
    final subtotal = cart.fold<int>(0, (s, e) => s + e.lineTotal);
    return StreamBuilder<StoreSettings>(
      stream: settings,
      builder: (context, s) {
        final st = s.data ?? StoreSettings();
        final fee = st.deliveryFees[area] ?? 0;
        if (cart.isEmpty && !busy) {
          return Scaffold(appBar: AppBar(title: const Text('Checkout')),
              body: EmptyState(icon: Icons.shopping_bag_outlined, title: 'Your cart is empty',
                  actionLabel: 'Start shopping', onAction: () => context.go('/')));
        }
        return Scaffold(
          appBar: AppBar(title: const Text('Checkout')),
          body: Form(
            key: _form,
            child: ListView(padding: const EdgeInsets.all(12), children: [
              _card('Delivery details', Icons.local_shipping_outlined, [
                TextFormField(controller: name, textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(labelText: 'Full name'),
                    validator: (v) => (v ?? '').trim().length < 2 ? 'Enter your name' : null),
                const SizedBox(height: 12),
                TextFormField(controller: phone, keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(labelText: 'Phone number', hintText: '0803 123 4567'),
                    validator: (v) => RegExp(r'^(\+?234|0)[789][01]\d{8}$').hasMatch((v ?? '').replaceAll(' ', ''))
                        ? null : 'Enter a valid Nigerian number'),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  key: ValueKey('area-${st.deliveryFees.length}-$area'),
                  initialValue: st.deliveryFees.containsKey(area) ? area : null,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Area in Kano'),
                  items: st.deliveryFees.entries.map((e) =>
                      DropdownMenuItem(value: e.key, child: Text('${e.key}  ·  ${naira(e.value)} delivery'))).toList(),
                  onChanged: (v) => setState(() => area = v),
                  validator: (v) => v == null ? 'Choose your area' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(controller: address, maxLines: 2, minLines: 1, decoration: const InputDecoration(labelText: 'House address'),
                    validator: (v) => (v ?? '').trim().isEmpty ? 'Enter your address' : null),
                const SizedBox(height: 12),
                TextFormField(controller: landmark, decoration: const InputDecoration(labelText: 'Landmark (optional)', hintText: 'Near …')),
              ]),
              const SizedBox(height: 10),
              _card('Payment', Icons.payments_outlined, [
                RadioGroup<String>(
                  groupValue: payment,
                  onChanged: (v) => setState(() => payment = v!),
                  child: Column(children: [
                    if (kHasFunctions && st.paystackEnabled)
                      const RadioListTile<String>(contentPadding: EdgeInsets.zero, value: 'paystack',
                          title: Text('Pay now with Paystack'), subtitle: Text('Card, bank transfer or USSD')),
                    const RadioListTile<String>(contentPadding: EdgeInsets.zero, value: 'cash',
                        title: Text('Cash on delivery'), subtitle: Text('Pay the rider when your items arrive')),
                    const RadioListTile<String>(contentPadding: EdgeInsets.zero, value: 'transfer',
                        title: Text('Transfer on delivery'), subtitle: Text('Transfer to us when your items arrive')),
                  ]),
                ),
              ]),
              const SizedBox(height: 10),
              _card('Order summary', Icons.receipt_long_outlined, [
                for (final it in cart) Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(children: [
                    Expanded(child: Text('${it.qty}× ${it.name}', maxLines: 2, overflow: TextOverflow.ellipsis)),
                    Text(naira(it.lineTotal)),
                  ]),
                ),
                const Divider(height: 20),
                _row('Subtotal', naira(subtotal)),
                _row('Delivery', area == null ? 'Choose area' : naira(fee)),
                const SizedBox(height: 4),
                _row('Total', naira(subtotal + fee), bold: true),
              ]),
              const SizedBox(height: 12),
            ]),
          ),
          bottomNavigationBar: Container(
            decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: AppColors.line))),
            child: SafeArea(child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: FilledButton(
                onPressed: busy || subtotal == 0 ? null : () => _place(st, subtotal),
                child: busy
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                    : Text(payment == 'paystack' ? 'Pay ${naira(subtotal + fee)}' : 'Place order · ${naira(subtotal + fee)}')),
            )),
          ),
        );
      },
    );
  }

  Widget _card(String title, IconData icon, List<Widget> children) => Card(child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(icon, size: 20, color: AppColors.orange), const SizedBox(width: 8),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          ]),
          const SizedBox(height: 12),
          ...children,
        ]),
      ));

  Widget _row(String a, String b, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(a, style: TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.normal, fontSize: bold ? 16 : 14)),
          Text(b, style: TextStyle(fontWeight: bold ? FontWeight.w900 : FontWeight.w600, fontSize: bold ? 18 : 14)),
        ]));
}
