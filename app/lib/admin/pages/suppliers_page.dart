import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../shared/models/product.dart';
import '../../shared/services/repo.dart';
import '../../shared/theme/app_theme.dart';
import '../widgets.dart';

class SupplierInfo {
  final String id, shopName, ownerName, phone, market, notes;
  int productCount = 0;
  SupplierInfo({this.id = '', required this.shopName, this.ownerName = '', this.phone = '', this.market = '', this.notes = ''});
}

/// Suppliers saved in `suppliers` plus any shop typed on a product (productPrivate.supplierShop).
class SuppliersPage extends StatefulWidget {
  const SuppliersPage({super.key});
  @override
  State<SuppliersPage> createState() => _S();
}

class _S extends State<SuppliersPage> {
  String q = '';
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.transparent,
        floatingActionButton: FloatingActionButton.extended(icon: const Icon(Icons.add), label: const Text('Add supplier'),
            onPressed: () => openEditor(context, (_) => SupplierEditor(s: SupplierInfo(shopName: '')))),
        body: StreamBuilder(
          stream: db.collection('suppliers').snapshots(),
          builder: (_, ss) => StreamBuilder<Map<String, ProductPrivate>>(
            stream: RepoAccess.repo.allPrivate(),
            builder: (_, ps) {
              if (!ss.hasData || !ps.hasData) return const Center(child: CircularProgressIndicator());
              final map = <String, SupplierInfo>{};
              for (final d in ss.data!.docs) {
                final m = d.data();
                final s = SupplierInfo(id: d.id, shopName: (m['shopName'] ?? '').toString(), ownerName: (m['ownerName'] ?? '').toString(),
                    phone: (m['phone'] ?? '').toString(), market: (m['market'] ?? '').toString(), notes: (m['notes'] ?? '').toString());
                map[s.shopName.trim().toLowerCase()] = s;
              }
              for (final p in ps.data!.values) {
                final k = p.supplierShop.trim().toLowerCase();
                if (k.isEmpty) continue;
                final s = map.putIfAbsent(k, () => SupplierInfo(shopName: p.supplierShop.trim(), phone: p.supplierPhone, market: p.marketLocation));
                s.productCount++;
              }
              final t = q.trim().toLowerCase();
              final list = map.values.where((s) => t.isEmpty || '${s.shopName} ${s.market} ${s.phone} ${s.ownerName}'.toLowerCase().contains(t)).toList()
                ..sort((a, b) => b.productCount.compareTo(a.productCount));
              return AdminPage(
                header: TextField(decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search shop, market or phone'),
                    onChanged: (v) => setState(() => q = v)),
                children: [
                  if (map.isEmpty) const SectionCard(title: 'No suppliers yet', children: [
                    Text('Suppliers appear here when you add one, or when you type a supplier shop on a product.'),
                  ]),
                  for (final s in list) Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Card(child: ListTile(
                      onTap: () => openEditor(context, (_) => SupplierEditor(s: s)),
                      leading: CircleAvatar(backgroundColor: Colors.purple.withValues(alpha: .1),
                          child: const Icon(Icons.storefront_outlined, color: Colors.purple)),
                      title: Text(s.shopName, style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text([if (s.market.isNotEmpty) s.market, if (s.phone.isNotEmpty) s.phone, '${s.productCount} product(s)',
                        if (s.id.isEmpty) 'from products'].join(' · ')),
                      trailing: s.phone.isEmpty ? null : IconButton(icon: const Icon(Icons.call_outlined, color: AppColors.success),
                          onPressed: () => launchUrl(Uri.parse('tel:${s.phone}'))),
                    )),
                  ),
                ],
              );
            },
          ),
        ),
      );
}

class SupplierEditor extends StatefulWidget {
  final SupplierInfo s;
  const SupplierEditor({super.key, required this.s});
  @override
  State<SupplierEditor> createState() => _E();
}

class _E extends State<SupplierEditor> {
  late final shop = TextEditingController(text: widget.s.shopName), owner = TextEditingController(text: widget.s.ownerName),
      phone = TextEditingController(text: widget.s.phone), market = TextEditingController(text: widget.s.market),
      notes = TextEditingController(text: widget.s.notes);
  bool saving = false;

  Future<void> _save() async {
    if (shop.text.trim().isEmpty) { toast(context, 'Enter the shop name'); return; }
    setState(() => saving = true);
    final data = {'shopName': shop.text.trim(), 'ownerName': owner.text.trim(), 'phone': phone.text.trim(),
        'market': market.text.trim(), 'notes': notes.text.trim()};
    if (widget.s.id.isEmpty) { await db.collection('suppliers').add(data); } else { await db.doc('suppliers/${widget.s.id}').set(data); }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => EditorScaffold(
        title: widget.s.id.isEmpty ? (widget.s.shopName.isEmpty ? 'Add supplier' : 'Save supplier') : 'Edit supplier',
        saving: saving, onSave: _save,
        actions: [if (widget.s.id.isNotEmpty) IconButton(icon: const Icon(Icons.delete_outline, color: AppColors.danger), onPressed: () async {
          if (!await confirm(context, 'Delete supplier?', 'Products keep their supplier text.')) return;
          await db.doc('suppliers/${widget.s.id}').delete();
          if (context.mounted) Navigator.pop(context);
        })],
        children: [
          TextField(controller: shop, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Shop name')),
          gap,
          TextField(controller: owner, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Owner name')),
          gap,
          TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone')),
          gap,
          TextField(controller: market, textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Market', hintText: 'Kantin Kwari, Sabon Gari, Singer…')),
          gap,
          TextField(controller: notes, maxLines: 3, decoration: const InputDecoration(labelText: 'Notes')),
        ],
      );
}
