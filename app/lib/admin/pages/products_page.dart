import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/models/category.dart';
import '../../shared/models/product.dart';
import '../../shared/money.dart';
import '../../shared/services/image_upload.dart';
import '../../shared/services/repo.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/widgets/net_image.dart';
import '../widgets.dart';

class ProductsPage extends ConsumerStatefulWidget {
  final bool isAdmin;
  const ProductsPage({super.key, this.isAdmin = true});
  @override
  ConsumerState<ProductsPage> createState() => _S();
}

class _S extends ConsumerState<ProductsPage> {
  String q = '';
  String? cat; // null = all
  String filter = 'all'; // all | featured | hidden | low

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(repoProvider);
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: widget.isAdmin ? FloatingActionButton.extended(
        icon: const Icon(Icons.add), label: const Text('Add product'),
        onPressed: () => openEditor(context, (_) => ProductEditor(isAdmin: widget.isAdmin))) : null,
      body: StreamBuilder<List<Category>>(
        stream: repo.allCategories(),
        builder: (_, cs) {
          final cats = cs.data ?? [];
          final catName = {for (final c in cats) c.id: c.name};
          return StreamBuilder<Map<String, ProductPrivate>>(
            stream: widget.isAdmin ? repo.allPrivate() : Stream.value(const {}),
            builder: (_, ps) {
              final priv = ps.data ?? {};
              return StreamBuilder<List<Product>>(
                stream: repo.allProducts(),
                builder: (_, s) {
                  if (s.hasError) return Center(child: Text('Error: ${s.error}'));
                  if (!s.hasData) return const Center(child: CircularProgressIndicator());
                  final all = s.data!;
                  final list = all.where((p) {
                    if (cat != null && p.categoryId != cat) return false;
                    if (filter == 'featured' && !p.featured) return false;
                    if (filter == 'hidden' && !p.hidden) return false;
                    if (filter == 'low' && p.stock > 2) return false;
                    final t = q.trim().toLowerCase();
                    return t.isEmpty || p.name.toLowerCase().contains(t)
                        || (priv[p.id]?.supplierShop.toLowerCase().contains(t) ?? false);
                  }).toList();
                  return AdminPage(
                    header: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      TextField(
                        decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search name or supplier'),
                        onChanged: (v) => setState(() => q = v)),
                      const SizedBox(height: 10),
                      SizedBox(height: 40, child: ListView(scrollDirection: Axis.horizontal, children: [
                        _chip('All categories', cat == null, () => setState(() => cat = null)),
                        for (final c in cats) _chip(c.name, cat == c.id, () => setState(() => cat = cat == c.id ? null : c.id)),
                      ])),
                      const SizedBox(height: 6),
                      SizedBox(height: 40, child: ListView(scrollDirection: Axis.horizontal, children: [
                        for (final f in const [('all', 'All'), ('featured', 'Featured'), ('hidden', 'Hidden'), ('low', 'Low stock')])
                          _chip(f.$2, filter == f.$1, () => setState(() => filter = f.$1), outlined: true),
                      ])),
                      const SizedBox(height: 6),
                      Text('${list.length} of ${all.length} products', style: const TextStyle(color: AppColors.muted)),
                    ]),
                    children: [
                      if (all.isEmpty) const SectionCard(title: 'No products yet', children: [
                        Text('Tap "Add product", or go to Settings › Import starter products.'),
                      ]),
                      for (final p in list) Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _ProductTile(p: p, priv: priv[p.id], categoryName: catName[p.categoryId] ?? 'No category',
                            isAdmin: widget.isAdmin,
                            onEdit: () => openEditor(context, (_) => ProductEditor(existing: p, isAdmin: widget.isAdmin))),
                      ),
                    ],
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  Widget _chip(String label, bool sel, VoidCallback onTap, {bool outlined = false}) => Padding(
        padding: const EdgeInsets.only(right: 6),
        child: ChoiceChip(label: Text(label), selected: sel, onSelected: (_) => onTap(), showCheckmark: false,
            selectedColor: AppColors.orange.withValues(alpha: .18),
            labelStyle: TextStyle(fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
                color: sel ? AppColors.orangeDark : AppColors.ink)),
      );
}

class _ProductTile extends StatelessWidget {
  final Product p;
  final ProductPrivate? priv;
  final String categoryName;
  final bool isAdmin;
  final VoidCallback onEdit;
  const _ProductTile({required this.p, required this.priv, required this.categoryName, required this.isAdmin, required this.onEdit});

  @override
  Widget build(BuildContext context) {
    final ref = db.doc('products/${p.id}');
    final hasCost = priv != null && priv!.costPrice > 0;
    final profit = hasCost ? priv!.margin(p.price) : 0;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ClipRRect(borderRadius: BorderRadius.circular(10),
                child: NetImage(p.images.isEmpty ? '' : p.images.first, width: 72, height: 72)),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text('$categoryName · Stock ${p.stock}', style: TextStyle(fontSize: 12.5,
                  color: p.stock <= 2 ? AppColors.danger : AppColors.muted)),
              const SizedBox(height: 4),
              Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Text(naira(p.price), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                if (isAdmin && hasCost) Pill('Profit ${naira(profit)} · ${priv!.marginPercent(p.price).toStringAsFixed(0)}%',
                    color: profit > 0 ? AppColors.success : AppColors.danger),
                if (isAdmin && !hasCost) const Pill('No cost price', color: AppColors.muted),
                if (p.featured) const Pill('Featured'),
                if (p.hidden) const Pill('Hidden', color: AppColors.muted),
              ]),
            ])),
            Column(children: [
              IconButton(visualDensity: VisualDensity.compact, tooltip: p.featured ? 'Unfeature' : 'Feature',
                  icon: Icon(p.featured ? Icons.star : Icons.star_border, color: p.featured ? AppColors.orange : null),
                  onPressed: () => ref.update({'featured': !p.featured})),
              IconButton(visualDensity: VisualDensity.compact, tooltip: p.hidden ? 'Show in app' : 'Hide from app',
                  icon: Icon(p.hidden ? Icons.visibility_off : Icons.visibility_outlined),
                  onPressed: () => ref.update({'hidden': !p.hidden})),
            ]),
          ]),
        ),
      ),
    );
  }
}

/// Add/edit form. Cost price and supplier info are saved to the admin-only `productPrivate` doc.
class ProductEditor extends ConsumerStatefulWidget {
  final Product? existing;
  final bool isAdmin;
  const ProductEditor({super.key, this.existing, this.isAdmin = true});
  @override
  ConsumerState<ProductEditor> createState() => _E();
}

class _E extends ConsumerState<ProductEditor> {
  late final e = widget.existing;
  late final name = TextEditingController(text: e?.name);
  late final desc = TextEditingController(text: e?.description);
  late final price = TextEditingController(text: e == null ? '' : '${e!.price}');
  late final oldPrice = TextEditingController(text: e?.oldPrice == null ? '' : '${e!.oldPrice}');
  late final stock = TextEditingController(text: e == null ? '' : '${e!.stock}');
  late final images = TextEditingController(text: (e?.images ?? []).join('\n'));
  final cost = TextEditingController(), shop = TextEditingController(),
      supplierPhone = TextEditingController(), market = TextEditingController();
  late String? categoryId = e?.categoryId;
  late bool featured = e?.featured ?? false, hidden = e?.hidden ?? false;
  bool uploading = false, saving = false;

  @override
  void initState() {
    super.initState();
    final id = e?.id;
    if (id != null && widget.isAdmin) {
      db.doc('productPrivate/$id').get().then((d) {
        if (!mounted) return;
        final pp = ProductPrivate.fromMap(d.data() ?? {});
        setState(() {
          cost.text = pp.costPrice == 0 ? '' : '${pp.costPrice}'; shop.text = pp.supplierShop;
          supplierPhone.text = pp.supplierPhone; market.text = pp.marketLocation;
        });
      });
    }
  }

  List<String> get _imageList => images.text.split(RegExp(r'[\n,]')).map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
  int get _sell => parseNaira(price.text);
  int get _cost => parseNaira(cost.text);

  Future<void> _upload() async {
    final st = (await db.doc('settings/store').get()).data() ?? {};
    final cloud = (st['cloudinaryCloudName'] ?? '').toString(), preset = (st['cloudinaryPreset'] ?? '').toString();
    if (!mounted) return;
    if (cloud.isEmpty || preset.isEmpty) {
      toast(context, 'Add Cloudinary cloud name and upload preset in Settings first, or paste an image link.');
      return;
    }
    setState(() => uploading = true);
    try {
      final url = await pickAndUploadImage(cloudName: cloud, preset: preset);
      if (url != null) setState(() => images.text = [..._imageList, url].join('\n'));
    } catch (err) {
      if (mounted) toast(context, '$err');
    } finally {
      if (mounted) setState(() => uploading = false);
    }
  }

  Future<void> _save() async {
    if (name.text.trim().isEmpty) { toast(context, 'Enter a product name'); return; }
    if (categoryId == null || categoryId!.isEmpty) { toast(context, 'Choose a category'); return; }
    if (_sell <= 0) { toast(context, 'Enter the selling price'); return; }
    setState(() => saving = true);
    try {
      final op = parseNaira(oldPrice.text);
      final p = Product(
        id: e?.id ?? '', name: name.text.trim(), description: desc.text.trim(), categoryId: categoryId!,
        price: _sell, oldPrice: op > _sell ? op : null, stock: parseNaira(stock.text), featured: featured, hidden: hidden,
        images: _imageList, flashPrice: e?.flashPrice, flashEndsAt: e?.flashEndsAt);
      await ref.read(repoProvider).saveProduct(p, widget.isAdmin ? ProductPrivate(costPrice: _cost, supplierShop: shop.text.trim(),
          supplierPhone: supplierPhone.text.trim(), marketLocation: market.text.trim()) : null);
      if (mounted) { toast(context, 'Saved ${p.name}'); Navigator.pop(context); }
    } catch (err) {
      if (mounted) toast(context, 'Could not save: $err');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> _delete() async {
    if (!await confirm(context, 'Delete product?', '"${e!.name}" will be removed from the app. This cannot be undone.')) return;
    await ref.read(repoProvider).deleteProduct(e!.id);
    if (mounted) { toast(context, 'Deleted'); Navigator.pop(context); }
  }

  Widget _num(TextEditingController c, String label) => TextField(controller: c, keyboardType: TextInputType.number,
      onChanged: (_) => setState(() {}), decoration: InputDecoration(labelText: label));

  @override
  Widget build(BuildContext context) {
    final imgs = _imageList;
    final profit = _sell - _cost;
    return EditorScaffold(
      title: e == null ? 'Add product' : 'Edit product',
      saving: saving, onSave: _save,
      actions: [if (e != null && widget.isAdmin) IconButton(tooltip: 'Delete', icon: const Icon(Icons.delete_outline, color: AppColors.danger), onPressed: _delete)],
      children: [
        TextField(controller: name, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Product name')),
        gap,
        StreamBuilder<List<Category>>(
          stream: ref.read(repoProvider).allCategories(),
          builder: (_, s) {
            final cats = s.data ?? [];
            return DropdownButtonFormField<String>(
              key: ValueKey('cat-${cats.length}'),
              initialValue: cats.any((c) => c.id == categoryId) ? categoryId : null,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Category'),
              items: [for (final c in cats) DropdownMenuItem(value: c.id, child: Text(c.name))],
              onChanged: (v) => setState(() => categoryId = v));
          },
        ),
        gap,
        TextField(controller: desc, maxLines: 3, minLines: 2, decoration: const InputDecoration(labelText: 'Description')),
        const SizedBox(height: 18),
        const Text('Photos', style: TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        if (imgs.isNotEmpty) SizedBox(height: 84, child: ListView(scrollDirection: Axis.horizontal, children: [
          for (final u in imgs) Padding(padding: const EdgeInsets.only(right: 8),
              child: ClipRRect(borderRadius: BorderRadius.circular(10), child: NetImage(u, width: 84, height: 84))),
        ])),
        if (imgs.isNotEmpty) gap,
        TextField(controller: images, maxLines: 3, minLines: 1, onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(labelText: 'Image links (one per line)', hintText: 'https://…')),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          icon: uploading ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.add_photo_alternate_outlined),
          label: const Text('Upload photo (Cloudinary)'),
          onPressed: uploading ? null : _upload),
        const SizedBox(height: 18),
        const Text('Price & stock', style: TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: _num(price, 'Selling price ₦')),
          const SizedBox(width: 10),
          Expanded(child: _num(oldPrice, 'Old price ₦ (optional)')),
        ]),
        gap,
        Row(children: [
          if (widget.isAdmin) ...[Expanded(child: _num(cost, 'Cost price ₦')), const SizedBox(width: 10)],
          Expanded(child: _num(stock, 'Stock')),
        ]),
        if (widget.isAdmin && _sell > 0 && _cost > 0) Container(
          margin: const EdgeInsets.only(top: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: (profit > 0 ? AppColors.success : AppColors.danger).withValues(alpha: .08),
              borderRadius: BorderRadius.circular(12)),
          child: Text('Profit per item: ${naira(profit)}  ·  margin ${(profit / _sell * 100).toStringAsFixed(1)}%',
              style: TextStyle(fontWeight: FontWeight.w700, color: profit > 0 ? AppColors.success : AppColors.danger)),
        ),
        const SizedBox(height: 8),
        SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Featured on home'), value: featured,
            onChanged: (v) => setState(() => featured = v)),
        SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Hidden from customers'), value: hidden,
            onChanged: (v) => setState(() => hidden = v)),
        if (widget.isAdmin) ...[
          const SizedBox(height: 10),
          const Row(children: [
            Text('Supplier', style: TextStyle(fontWeight: FontWeight.w800)),
            SizedBox(width: 8),
            Pill('Admin only', color: AppColors.muted),
          ]),
          const SizedBox(height: 8),
          TextField(controller: shop, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Supplier shop')),
          gap,
          TextField(controller: supplierPhone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Supplier phone')),
          gap,
          TextField(controller: market, textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Market location', hintText: 'e.g. Kantin Kwari, Sabon Gari')),
        ],
      ],
    );
  }
}

