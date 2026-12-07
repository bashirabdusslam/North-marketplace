import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/models/product.dart';
import '../../shared/money.dart';
import '../../shared/services/repo.dart';
import '../../shared/services/image_upload.dart';

class ProductsPage extends ConsumerWidget {
  const ProductsPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        floatingActionButton: FloatingActionButton.extended(
          icon: const Icon(Icons.add), label: const Text('Add product'),
          onPressed: () => showDialog(context: context, builder: (_) => const ProductEditor())),
        body: StreamBuilder(
          stream: FirebaseFirestore.instance.collection('products').snapshots(),
          builder: (_, s) => ListView(children: ((s.data?.docs ?? []).toList()
                ..sort((a, b) => (a.data()['name'] ?? '').toString().compareTo((b.data()['name'] ?? '').toString())))
              .map((d) {
            final p = Product.fromDoc(d);
            return ListTile(
              title: Text(p.name),
              subtitle: Text('Stock ${p.stock}${p.hidden ? ' · hidden' : ''}${p.featured ? ' · featured' : ''}'),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(naira(p.price), style: const TextStyle(fontWeight: FontWeight.w700)),
                IconButton(tooltip: p.hidden ? 'Show' : 'Hide',
                    icon: Icon(p.hidden ? Icons.visibility_off : Icons.visibility),
                    onPressed: () => d.reference.update({'hidden': !p.hidden})),
                IconButton(tooltip: 'Feature', icon: Icon(p.featured ? Icons.star : Icons.star_border),
                    onPressed: () => d.reference.update({'featured': !p.featured})),
                IconButton(icon: const Icon(Icons.edit),
                    onPressed: () => showDialog(context: context, builder: (_) => ProductEditor(existing: p))),
              ]),
            );
          }).toList()),
        ),
      );
}

/// Add/edit form. Cost price and supplier info are saved to the admin-only `productPrivate` doc.
class ProductEditor extends ConsumerStatefulWidget {
  final Product? existing;
  const ProductEditor({super.key, this.existing});
  @override
  ConsumerState<ProductEditor> createState() => _E();
}

class _E extends ConsumerState<ProductEditor> {
  late final name = TextEditingController(text: widget.existing?.name);
  late final desc = TextEditingController(text: widget.existing?.description);
  late final price = TextEditingController(text: widget.existing?.price.toString());
  late final stock = TextEditingController(text: widget.existing?.stock.toString());
  final cost = TextEditingController(), shop = TextEditingController(),
      supplierPhone = TextEditingController(), market = TextEditingController(), imageUrl = TextEditingController();
  String? categoryId;
  bool uploading = false;

  Future<void> _upload() async {
    final st = (await FirebaseFirestore.instance.doc('settings/store').get()).data() ?? {};
    final cloud = (st['cloudinaryCloudName'] ?? '') as String, preset = (st['cloudinaryPreset'] ?? '') as String;
    if (cloud.isEmpty || preset.isEmpty) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Add Cloudinary cloud name and upload preset in Settings first.')));
      return;
    }
    setState(() => uploading = true);
    try {
      final url = await pickAndUploadImage(cloudName: cloud, preset: preset);
      if (url != null) setState(() => imageUrl.text = url);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    } finally {
      if (mounted) setState(() => uploading = false);
    }
  }

  @override
  void initState() {
    super.initState();
    categoryId = widget.existing?.categoryId;
    final id = widget.existing?.id;
    if (id != null) {
      FirebaseFirestore.instance.doc('productPrivate/$id').get().then((d) {
        final pp = ProductPrivate.fromMap(d.data() ?? {});
        setState(() {
          cost.text = pp.costPrice.toString(); shop.text = pp.supplierShop;
          supplierPhone.text = pp.supplierPhone; market.text = pp.marketLocation;
        });
      });
    }
  }

  int get _sell => int.tryParse(price.text) ?? 0;
  int get _cost => int.tryParse(cost.text) ?? 0;

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.existing == null ? 'Add product' : 'Edit product'),
        content: SizedBox(width: 520, child: SingleChildScrollView(child: Column(children: [
          TextField(controller: name, decoration: const InputDecoration(labelText: 'Name')),
          const SizedBox(height: 8),
          StreamBuilder(
            stream: FirebaseFirestore.instance.collection('categories').orderBy('order').snapshots(),
            builder: (_, s) => DropdownButtonFormField<String>(
              value: categoryId, decoration: const InputDecoration(labelText: 'Category'),
              items: (s.data?.docs ?? []).map((d) => DropdownMenuItem(value: d.id, child: Text(d['name']))).toList(),
              onChanged: (v) => setState(() => categoryId = v)),
          ),
          const SizedBox(height: 8),
          TextField(controller: desc, maxLines: 3, decoration: const InputDecoration(labelText: 'Description')),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: TextField(controller: imageUrl, decoration: const InputDecoration(labelText: 'Image URL'))),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              icon: uploading ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.upload),
              label: const Text('Upload photo'),
              onPressed: uploading ? null : _upload),
          ]),
          if (imageUrl.text.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8),
              child: Image.network(imageUrl.text, height: 120, errorBuilder: (_, __, ___) => const Text('Image not loading'))),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: TextField(controller: cost, keyboardType: TextInputType.number, onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(labelText: 'Cost price ₦ (admin only)'))),
            const SizedBox(width: 8),
            Expanded(child: TextField(controller: price, keyboardType: TextInputType.number, onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(labelText: 'Selling price ₦'))),
            const SizedBox(width: 8),
            Expanded(child: TextField(controller: stock, keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Stock'))),
          ]),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text('Profit per item: ${naira(_sell - _cost)}'
                '${_sell > 0 ? '  (${((_sell - _cost) / _sell * 100).toStringAsFixed(1)}%)' : ''}',
                style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
          TextField(controller: shop, decoration: const InputDecoration(labelText: 'Supplier shop (admin only)')),
          const SizedBox(height: 8),
          TextField(controller: supplierPhone, decoration: const InputDecoration(labelText: 'Supplier phone (admin only)')),
          const SizedBox(height: 8),
          TextField(controller: market, decoration: const InputDecoration(labelText: 'Market location, e.g. Kantin Kwari')),
        ]))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: () async {
            final e = widget.existing;
            final p = Product(
              id: e?.id ?? '', name: name.text.trim(), description: desc.text.trim(), categoryId: categoryId ?? '',
              price: _sell, stock: int.tryParse(stock.text) ?? 0, featured: e?.featured ?? false, hidden: e?.hidden ?? false,
              images: imageUrl.text.trim().isEmpty ? (e?.images ?? []) : [imageUrl.text.trim(), ...?e?.images]);
            await ref.read(repoProvider).saveProduct(p, ProductPrivate(costPrice: _cost, supplierShop: shop.text.trim(),
                supplierPhone: supplierPhone.text.trim(), marketLocation: market.text.trim()));
            if (context.mounted) Navigator.pop(context);
          }, child: const Text('Save')),
        ],
      );
}
