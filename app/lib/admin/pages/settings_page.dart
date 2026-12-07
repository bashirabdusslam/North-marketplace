import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import '../../shared/models/store_settings.dart';
import '../../shared/config.dart';
import '../../shared/money.dart';
import '../../shared/services/repo.dart';
import '../../shared/theme/app_theme.dart';
import '../widgets.dart';

/// Admin › Settings: store info, delivery fees, photos, setup tools, payments.
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _S();
}

class _FeeRow {
  final area = TextEditingController(), fee = TextEditingController();
  _FeeRow([String a = '', int? f]) { area.text = a; fee.text = f == null ? '' : '$f'; }
}

class _S extends State<SettingsPage> {
  final storeName = TextEditingController(), whatsapp = TextEditingController();
  final cloudName = TextEditingController(), preset = TextEditingController();
  final secretKey = TextEditingController(), publicKey = TextEditingController();
  List<_FeeRow> fees = [];
  bool payOnDelivery = true, loaded = false, saving = false, hideSecret = true, importing = false, seeding = false;
  final _doc = FirebaseFirestore.instance.doc('settings/store');
  FirebaseFunctions get _fn => FirebaseFunctions.instanceFor(region: 'europe-west1');

  String get webhookUrl =>
      'https://europe-west1-${Firebase.app().options.projectId}.cloudfunctions.net/paystackWebhook';

  void _fill(Map<String, dynamic>? raw) {
    final st = StoreSettings.fromMap(raw);
    storeName.text = st.storeName; whatsapp.text = st.whatsappNumber; payOnDelivery = st.payOnDelivery;
    cloudName.text = st.cloudinaryCloudName; preset.text = st.cloudinaryPreset;
    fees = [for (final e in st.deliveryFees.entries) _FeeRow(e.key, e.value)];
  }

  Future<void> _saveStore() async {
    final feeMap = <String, int>{};
    for (final r in fees) {
      if (r.area.text.trim().isNotEmpty) feeMap[r.area.text.trim()] = parseNaira(r.fee.text);
    }
    setState(() => saving = true);
    try {
      await _doc.set({'storeName': storeName.text.trim(), 'whatsappNumber': whatsapp.text.trim(),
          'payOnDelivery': payOnDelivery, 'deliveryFees': feeMap, 'currency': 'NGN',
          'cloudinaryCloudName': cloudName.text.trim(), 'cloudinaryPreset': preset.text.trim()}, SetOptions(merge: true));
      // Firestore merge keeps removed map keys; replace the fee map exactly.
      await _doc.update({'deliveryFees': feeMap});
      if (mounted) toast(context, 'Settings saved');
    } catch (e) {
      if (mounted) toast(context, 'Could not save: $e');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> _import() async {
    setState(() => importing = true);
    try {
      final r = await RepoAccess.repo.importStarterProducts();
      if (!mounted) return;
      toast(context, r.products == 0 && r.skipped == 0
          ? 'The starter product list is empty.'
          : 'Added ${r.products} product(s) and ${r.categories} new categor${r.categories == 1 ? 'y' : 'ies'}. '
            '${r.skipped} already existed and were skipped.');
    } catch (e) {
      if (mounted) toast(context, 'Import failed: $e');
    } finally {
      if (mounted) setState(() => importing = false);
    }
  }

  Future<void> _savePaystack() async {
    setState(() => saving = true);
    try {
      await _fn.httpsCallable('savePaystackKeys').call({
        'secretKey': secretKey.text.trim(), 'publicKey': publicKey.text.trim(), 'enabled': true});
      secretKey.clear();
      if (mounted) toast(context, 'Paystack connected');
    } on FirebaseFunctionsException catch (e) {
      if (mounted) toast(context, e.message ?? 'Could not save key');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: _doc.snapshots(),
        builder: (_, snap) {
          if (snap.hasData && !loaded) { loaded = true; _fill(snap.data!.data()); }
          final st = StoreSettings.fromMap(snap.data?.data());
          return AdminPage(children: [
            SectionCard(title: 'Store', children: [
              TextField(controller: storeName, decoration: const InputDecoration(labelText: 'Store name')),
              gap,
              TextField(controller: whatsapp, keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'WhatsApp number', hintText: '2348031234567')),
              SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Pay on delivery'),
                  subtitle: const Text('Cash or transfer to the rider'),
                  value: payOnDelivery, onChanged: (v) => setState(() => payOnDelivery = v)),
            ]),
            gap,
            SectionCard(title: 'Delivery fee per area', subtitle: 'Customers pick their area at checkout', children: [
              for (final r in fees) Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(children: [
                  Expanded(flex: 3, child: TextField(controller: r.area, textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(labelText: 'Area'))),
                  const SizedBox(width: 8),
                  Expanded(flex: 2, child: TextField(controller: r.fee, keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Fee ₦'))),
                  IconButton(icon: const Icon(Icons.remove_circle_outline, color: AppColors.danger),
                      onPressed: () => setState(() => fees.remove(r))),
                ]),
              ),
              Align(alignment: Alignment.centerLeft, child: TextButton.icon(
                  onPressed: () => setState(() => fees.add(_FeeRow())), icon: const Icon(Icons.add), label: const Text('Add area'))),
            ]),
            gap,
            SectionCard(title: 'Product photos (Cloudinary)', subtitle: 'Free photo hosting for the upload button', children: [
              TextField(controller: cloudName, decoration: const InputDecoration(labelText: 'Cloud name')),
              gap,
              TextField(controller: preset, decoration: const InputDecoration(labelText: 'Unsigned upload preset')),
              const SizedBox(height: 6),
              const Text('Cloudinary › Settings › Upload › Upload presets › Add, Signing mode: Unsigned.',
                  style: TextStyle(color: AppColors.muted, fontSize: 12.5)),
            ]),
            gap,
            FilledButton.icon(onPressed: saving ? null : _saveStore, icon: const Icon(Icons.save_outlined),
                label: Text(saving ? 'Saving…' : 'Save settings')),
            const SizedBox(height: 20),
            SectionCard(title: 'Setup tools', children: [
              const Text('Add starter data: the starter categories (Sewing Materials, Kitchen & Home…) and example delivery fees. '
                  'Existing categories and fees are kept.'),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                  icon: seeding ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.auto_fix_high),
                  onPressed: seeding ? null : () async {
                    setState(() => seeding = true);
                    try { await RepoAccess.repo.seedStarterData(); loaded = false; if (context.mounted) toast(context, 'Starter data added'); }
                    catch (e) { if (context.mounted) toast(context, 'Failed: $e'); }
                    finally { if (mounted) setState(() => seeding = false); }
                  },
                  label: const Text('Add starter data')),
              const Divider(height: 28),
              const Text('Import starter products: adds the products packed with the app (with photos), '
                  'creating missing categories. Products whose name already exists are skipped, so it is safe to tap again.'),
              const SizedBox(height: 8),
              FilledButton.tonalIcon(
                  icon: importing ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.download),
                  onPressed: importing ? null : _import,
                  label: const Text('Import starter products')),
            ]),
            gap,
            if (!kHasFunctions) const SectionCard(title: 'Online payment (Paystack)', children: [
              Text('Online payment needs the Firebase Blaze plan. Right now customers pay on delivery (cash or transfer).',
                  style: TextStyle(color: AppColors.muted)),
            ]) else SectionCard(title: 'Online payment (Paystack)', children: [
              Text(st.paystackKeyLast4.isNotEmpty
                  ? 'Connected (${st.paystackMode.toUpperCase()} key ending ${st.paystackKeyLast4})' : 'Not connected yet'),
              gap,
              TextField(controller: publicKey, decoration: const InputDecoration(labelText: 'Public key (pk_…)')),
              gap,
              TextField(controller: secretKey, obscureText: hideSecret, autocorrect: false, enableSuggestions: false,
                  decoration: InputDecoration(labelText: 'Secret key (sk_…)',
                    suffixIcon: IconButton(icon: Icon(hideSecret ? Icons.visibility : Icons.visibility_off),
                        onPressed: () => setState(() => hideSecret = !hideSecret)))),
              gap,
              FilledButton(onPressed: saving ? null : _savePaystack, child: const Text('Save Paystack keys')),
              gap,
              Row(children: [
                Expanded(child: SelectableText('Webhook: $webhookUrl', style: const TextStyle(fontSize: 12))),
                IconButton(icon: const Icon(Icons.copy), onPressed: () { Clipboard.setData(ClipboardData(text: webhookUrl)); toast(context, 'Copied'); }),
              ]),
            ]),
          ]);
        },
      );
}
