import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import '../../shared/models/store_settings.dart';
import '../../shared/config.dart';
import '../../shared/services/repo.dart';

/// Admin > Settings: store info + Payments (Paystack keys).
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _S();
}

class _S extends State<SettingsPage> {
  final storeName = TextEditingController(), whatsapp = TextEditingController();
  final cloudName = TextEditingController(), preset = TextEditingController(), fees = TextEditingController();
  final secretKey = TextEditingController(), publicKey = TextEditingController();
  bool payOnDelivery = true, loaded = false, saving = false, hideSecret = true;
  final _doc = FirebaseFirestore.instance.doc('settings/store');
  final _fn = FirebaseFunctions.instanceFor(region: 'europe-west1');

  String get webhookUrl =>
      'https://europe-west1-${Firebase.app().options.projectId}.cloudfunctions.net/paystackWebhook';

  void _toast(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _saveStore() async {
    final feeMap = <String, int>{};
    for (final line in fees.text.split('\n')) {
      final parts = line.split(':');
      if (parts.length == 2 && int.tryParse(parts[1].trim()) != null && parts[0].trim().isNotEmpty) {
        feeMap[parts[0].trim()] = int.parse(parts[1].trim());
      }
    }
    await _doc.set({'storeName': storeName.text.trim(), 'whatsappNumber': whatsapp.text.trim(),
        'payOnDelivery': payOnDelivery, 'deliveryFees': feeMap,
        'cloudinaryCloudName': cloudName.text.trim(), 'cloudinaryPreset': preset.text.trim()}, SetOptions(merge: true));
    _toast('Store settings saved');
  }

  Future<void> _savePaystack() async {
    setState(() => saving = true);
    try {
      await _fn.httpsCallable('savePaystackKeys').call({
        'secretKey': secretKey.text.trim(), 'publicKey': publicKey.text.trim(), 'enabled': true});
      secretKey.clear();
      _toast('Paystack connected');
    } on FirebaseFunctionsException catch (e) {
      _toast(e.message ?? 'Could not save key');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> _toggle(bool v) async {
    try { await _fn.httpsCallable('savePaystackKeys').call({'enabled': v}); }
    on FirebaseFunctionsException catch (e) { _toast(e.message ?? 'Error'); }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: _doc.snapshots(),
        builder: (_, snap) {
          final st = StoreSettings.fromMap(snap.data?.data());
          if (snap.hasData && !loaded) {
            loaded = true;
            storeName.text = st.storeName; whatsapp.text = st.whatsappNumber; payOnDelivery = st.payOnDelivery;
            final raw = snap.data?.data() ?? {};
            cloudName.text = (raw['cloudinaryCloudName'] ?? '') as String;
            preset.text = (raw['cloudinaryPreset'] ?? '') as String;
            fees.text = st.deliveryFees.entries.map((e) => '${e.key}: ${e.value}').join('\n');
          }
          final connected = st.paystackKeyLast4.isNotEmpty;
          return ListView(padding: const EdgeInsets.all(24), children: [
            Text('Settings', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 16),
            _card('Store', [
              TextField(controller: storeName, decoration: const InputDecoration(labelText: 'Store name')),
              const SizedBox(height: 12),
              TextField(controller: whatsapp, decoration: const InputDecoration(labelText: 'WhatsApp number, e.g. 2348031234567')),
              const SizedBox(height: 12),
              TextField(controller: fees, maxLines: 7, decoration: const InputDecoration(
                  labelText: 'Delivery fee per area (one per line, Area: Naira)', hintText: 'Fagge: 1000\nGwale: 1000')),
              const SizedBox(height: 12),
              TextField(controller: cloudName, decoration: const InputDecoration(labelText: 'Cloudinary cloud name (for product photos)')),
              const SizedBox(height: 12),
              TextField(controller: preset, decoration: const InputDecoration(labelText: 'Cloudinary unsigned upload preset')),
              SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Allow pay on delivery'),
                  value: payOnDelivery, onChanged: (v) => setState(() => payOnDelivery = v)),
              Align(alignment: Alignment.centerRight,
                  child: FilledButton(onPressed: _saveStore, child: const Text('Save store settings'))),
            ]),
            const SizedBox(height: 16),
            _card('First-time setup', [
              const Text('Adds the starter categories (Sewing Materials, Kitchen & Home…) and example delivery fees. Safe to run again.'),
              const SizedBox(height: 10),
              Align(alignment: Alignment.centerRight, child: OutlinedButton(
                  onPressed: () async { await RepoAccess.repo.seedStarterData(); loaded = false; _toast('Starter data added'); },
                  child: const Text('Add starter data'))),
            ]),
            const SizedBox(height: 16),
            if (!kHasFunctions) _card('Payments: Paystack', [
              const Text('Online payment needs the Firebase Blaze plan. Right now customers pay on delivery (cash or transfer). '
                  'When Blaze is on, this section lets you enter your Paystack keys.'),
            ]) else _card('Payments: Paystack', [
              Row(children: [
                Icon(connected ? Icons.check_circle : Icons.error_outline,
                    color: connected ? Colors.green : Colors.orange),
                const SizedBox(width: 8),
                Expanded(child: Text(connected
                    ? 'Connected (${st.paystackMode.toUpperCase()} key ending ${st.paystackKeyLast4})'
                    : 'Not connected yet')),
                if (connected) Switch(value: st.paystackEnabled, onChanged: _toggle),
              ]),
              if (connected) Text(st.paystackEnabled ? 'Customers can pay online at checkout.' : 'Online payment is turned off.',
                  style: const TextStyle(color: Colors.grey)),
              const Divider(height: 28),
              TextField(controller: publicKey, onChanged: (_) => setState(() {}), decoration: const InputDecoration(
                  labelText: 'Public key (pk_live_… or pk_test_…)')),
              const SizedBox(height: 12),
              TextField(controller: secretKey, obscureText: hideSecret, onChanged: (_) => setState(() {}), autocorrect: false, enableSuggestions: false,
                  decoration: InputDecoration(
                    labelText: connected ? 'New secret key (leave empty to keep current)' : 'Secret key (sk_live_… or sk_test_…)',
                    suffixIcon: IconButton(icon: Icon(hideSecret ? Icons.visibility : Icons.visibility_off),
                        onPressed: () => setState(() => hideSecret = !hideSecret)))),
              const SizedBox(height: 6),
              const Text('Find these in Paystack dashboard › Settings › API Keys & Webhooks. '
                  'The secret key is checked with Paystack, stored safely on the server, and never shown again.',
                  style: TextStyle(color: Colors.grey, fontSize: 12)),
              const SizedBox(height: 12),
              Align(alignment: Alignment.centerRight, child: FilledButton(
                  onPressed: saving || secretKey.text.isEmpty && publicKey.text.isEmpty ? null : _savePaystack,
                  child: saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text('Save Paystack keys'))),
              const Divider(height: 28),
              const Text('Webhook URL: paste this in Paystack › Settings › API Keys & Webhooks › Live Webhook URL',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              Row(children: [
                Expanded(child: SelectableText(webhookUrl, style: const TextStyle(fontFamily: 'monospace'))),
                IconButton(icon: const Icon(Icons.copy), onPressed: () {
                  Clipboard.setData(ClipboardData(text: webhookUrl)); _toast('Copied');
                }),
              ]),
            ]),
          ]);
        },
      );

  Widget _card(String title, List<Widget> children) => Card(child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 14), ...children,
        ]),
      ));
}
