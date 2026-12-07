import 'package:flutter/material.dart';
import '../../shared/models/category.dart';
import '../../shared/models/product.dart';
import '../../shared/models/promotion.dart';
import '../../shared/services/image_upload.dart';
import '../../shared/services/repo.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/widgets/net_image.dart';
import '../widgets.dart';

class PromotionsPage extends StatelessWidget {
  const PromotionsPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.transparent,
        floatingActionButton: FloatingActionButton.extended(icon: const Icon(Icons.add), label: const Text('Add banner'),
            onPressed: () => openEditor(context, (_) => const PromotionEditor())),
        body: StreamBuilder<List<Promotion>>(
          stream: RepoAccess.repo.allPromotions(),
          builder: (_, s) {
            if (!s.hasData) return const Center(child: CircularProgressIndicator());
            final list = s.data!;
            return AdminPage(
              header: const Text('Banner slides on the customer home screen. Use wide images (about 2:1).',
                  style: TextStyle(color: AppColors.muted)),
              children: [
                if (list.isEmpty) const SectionCard(title: 'No banners yet', children: [Text('Add a banner to show offers on the app home screen.')]),
                for (final p in list) Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => openEditor(context, (_) => PromotionEditor(existing: p)),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        AspectRatio(aspectRatio: 2.4, child: NetImage(p.imageUrl)),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
                          child: Row(children: [
                            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(p.title.isEmpty ? '(no title)' : p.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                              Text(p.linkLabel.isEmpty ? 'No link' : 'Opens: ${p.linkLabel}',
                                  style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
                            ])),
                            Switch(value: p.active, onChanged: (v) => db.doc('promotions/${p.id}').update({'active': v})),
                          ]),
                        ),
                      ]),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      );
}

class PromotionEditor extends StatefulWidget {
  final Promotion? existing;
  const PromotionEditor({super.key, this.existing});
  @override
  State<PromotionEditor> createState() => _E();
}

class _E extends State<PromotionEditor> {
  late final title = TextEditingController(text: widget.existing?.title);
  late final subtitle = TextEditingController(text: widget.existing?.subtitle);
  late final image = TextEditingController(text: widget.existing?.imageUrl);
  late String linkType = (widget.existing?.link ?? '').startsWith('/c/') ? 'category'
      : (widget.existing?.link ?? '').startsWith('/p/') ? 'product' : 'none';
  late String? linkId = _idFrom(widget.existing?.link ?? '');
  late bool active = widget.existing?.active ?? true;
  bool saving = false, uploading = false;

  static String? _idFrom(String link) {
    if (link.length < 4) return null;
    return link.substring(3).split('?').first;
  }

  Future<void> _upload() async {
    final st = (await db.doc('settings/store').get()).data() ?? {};
    final cloud = (st['cloudinaryCloudName'] ?? '').toString(), preset = (st['cloudinaryPreset'] ?? '').toString();
    if (!mounted) return;
    if (cloud.isEmpty || preset.isEmpty) { toast(context, 'Add Cloudinary details in Settings first, or paste an image link.'); return; }
    setState(() => uploading = true);
    try {
      final url = await pickAndUploadImage(cloudName: cloud, preset: preset);
      if (url != null) setState(() => image.text = url);
    } catch (e) { if (mounted) toast(context, '$e'); }
    finally { if (mounted) setState(() => uploading = false); }
  }

  Future<void> _save(List<Category> cats, List<Product> prods) async {
    if (image.text.trim().isEmpty) { toast(context, 'Add an image link'); return; }
    setState(() => saving = true);
    var link = '', label = '';
    if (linkType == 'category' && linkId != null) {
      final c = cats.where((c) => c.id == linkId).firstOrNull;
      if (c != null) { link = '/c/${c.id}?name=${Uri.encodeComponent(c.name)}'; label = 'Category: ${c.name}'; }
    } else if (linkType == 'product' && linkId != null) {
      final p = prods.where((p) => p.id == linkId).firstOrNull;
      if (p != null) { link = '/p/${p.id}'; label = 'Product: ${p.name}'; }
    }
    var order = widget.existing?.order;
    if (order == null) {
      final all = await RepoAccess.repo.allPromotions().first;
      order = all.isEmpty ? 0 : all.map((e) => e.order).reduce((a, b) => a > b ? a : b) + 1;
    }
    await RepoAccess.repo.savePromotion(Promotion(id: widget.existing?.id ?? '', title: title.text.trim(), subtitle: subtitle.text.trim(),
        imageUrl: image.text.trim(), link: link, linkLabel: label, active: active, order: order));
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<List<Category>>(
        stream: RepoAccess.repo.allCategories(),
        builder: (_, cs) => StreamBuilder<List<Product>>(
          stream: RepoAccess.repo.allProducts(),
          builder: (_, ps) {
            final cats = cs.data ?? [], prods = ps.data ?? [];
            final options = linkType == 'category'
                ? [for (final c in cats) DropdownMenuItem(value: c.id, child: Text(c.name))]
                : [for (final p in prods) DropdownMenuItem(value: p.id, child: Text(p.name, overflow: TextOverflow.ellipsis))];
            return EditorScaffold(
              title: widget.existing == null ? 'Add banner' : 'Edit banner',
              saving: saving, onSave: () => _save(cats, prods),
              actions: [if (widget.existing != null) IconButton(icon: const Icon(Icons.delete_outline, color: AppColors.danger), onPressed: () async {
                if (!await confirm(context, 'Delete banner?', 'Remove this banner from the app?')) return;
                await db.doc('promotions/${widget.existing!.id}').delete();
                if (context.mounted) Navigator.pop(context);
              })],
              children: [
                ClipRRect(borderRadius: BorderRadius.circular(12),
                    child: AspectRatio(aspectRatio: 2.4, child: NetImage(image.text.trim()))),
                gap,
                TextField(controller: image, onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(labelText: 'Image link', hintText: 'https://…')),
                const SizedBox(height: 8),
                OutlinedButton.icon(onPressed: uploading ? null : _upload,
                    icon: uploading ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.upload),
                    label: const Text('Upload image (Cloudinary)')),
                gap,
                TextField(controller: title, decoration: const InputDecoration(labelText: 'Title (shown on banner)', hintText: 'e.g. Sallah sale: 10% off')),
                gap,
                TextField(controller: subtitle, decoration: const InputDecoration(labelText: 'Small text (optional)')),
                const SizedBox(height: 16),
                const Text('When tapped, open', style: TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'none', label: Text('Nothing')),
                    ButtonSegment(value: 'category', label: Text('Category')),
                    ButtonSegment(value: 'product', label: Text('Product')),
                  ],
                  selected: {linkType},
                  onSelectionChanged: (v) => setState(() { linkType = v.first; linkId = null; }),
                ),
                if (linkType != 'none') ...[
                  gap,
                  DropdownButtonFormField<String>(
                    key: ValueKey('$linkType-${options.length}'),
                    initialValue: options.any((o) => o.value == linkId) ? linkId : null,
                    isExpanded: true,
                    decoration: InputDecoration(labelText: linkType == 'category' ? 'Category' : 'Product'),
                    items: options, onChanged: (v) => setState(() => linkId = v)),
                ],
                const SizedBox(height: 8),
                SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Active (show in app)'), value: active,
                    onChanged: (v) => setState(() => active = v)),
              ],
            );
          },
        ),
      );
}
