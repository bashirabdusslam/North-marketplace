import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/category_icons.dart';
import '../../shared/models/category.dart';
import '../../shared/services/repo.dart';
import '../../shared/theme/app_theme.dart';
import '../widgets.dart';

class CategoriesPage extends ConsumerWidget {
  const CategoriesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(repoProvider);
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(icon: const Icon(Icons.add), label: const Text('Add category'),
          onPressed: () => openEditor(context, (_) => const CategoryEditor())),
      body: StreamBuilder<List<Category>>(
        stream: repo.allCategories(),
        builder: (_, s) {
          if (!s.hasData) return const Center(child: CircularProgressIndicator());
          final cats = s.data!;
          final pad = isNarrow(context) ? 12.0 : 24.0;
          if (cats.isEmpty) {
            return AdminPage(children: [SectionCard(title: 'No categories yet', children: [
              const Text('Add one with the button below, or add the starter set (Sewing Materials, Kitchen & Home…).'),
              gap,
              OutlinedButton(onPressed: () async { await repo.seedStarterData(); if (context.mounted) toast(context, 'Starter categories added'); },
                  child: const Text('Add starter categories')),
            ])]);
          }
          return Center(child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1100),
            child: ReorderableListView.builder(
              padding: EdgeInsets.fromLTRB(pad, pad, pad, 96),
              header: const Padding(padding: EdgeInsets.only(bottom: 10),
                  child: Text('Drag ≡ to change the order customers see.', style: TextStyle(color: AppColors.muted))),
              itemCount: cats.length,
              buildDefaultDragHandles: false,
              onReorder: (a, b) {
                final l = [...cats];
                if (b > a) b--;
                l.insert(b, l.removeAt(a));
                repo.reorderCategories(l);
              },
              itemBuilder: (_, i) {
                final c = cats[i];
                return Padding(
                  key: ValueKey(c.id),
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(child: ListTile(
                    contentPadding: const EdgeInsets.only(left: 12, right: 4),
                    leading: CircleAvatar(backgroundColor: AppColors.orange.withValues(alpha: .12),
                        child: Icon(categoryIcon(c.iconName), color: AppColors.orange)),
                    title: Text(c.name, style: TextStyle(fontWeight: FontWeight.w700, color: c.hidden ? AppColors.muted : AppColors.ink)),
                    subtitle: c.hidden ? const Text('Hidden from customers') : null,
                    onTap: () => openEditor(context, (_) => CategoryEditor(existing: c)),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      IconButton(tooltip: c.hidden ? 'Show' : 'Hide',
                          icon: Icon(c.hidden ? Icons.visibility_off : Icons.visibility_outlined),
                          onPressed: () => db.doc('categories/${c.id}').update({'hidden': !c.hidden})),
                      ReorderableDragStartListener(index: i,
                          child: const Padding(padding: EdgeInsets.all(8), child: Icon(Icons.drag_handle))),
                    ]),
                  )),
                );
              },
            ),
          ));
        },
      ),
    );
  }
}

class CategoryEditor extends ConsumerStatefulWidget {
  final Category? existing;
  const CategoryEditor({super.key, this.existing});
  @override
  ConsumerState<CategoryEditor> createState() => _E();
}

class _E extends ConsumerState<CategoryEditor> {
  late final name = TextEditingController(text: widget.existing?.name);
  late final image = TextEditingController(text: widget.existing?.imageUrl);
  late String icon = widget.existing?.iconName ?? 'category';
  late bool hidden = widget.existing?.hidden ?? false;
  bool saving = false;

  Future<void> _save() async {
    if (name.text.trim().isEmpty) { toast(context, 'Enter a name'); return; }
    setState(() => saving = true);
    final repo = ref.read(repoProvider);
    var order = widget.existing?.order;
    if (order == null) {
      final all = await repo.allCategories().first;
      order = all.isEmpty ? 0 : all.map((c) => c.order).reduce((a, b) => a > b ? a : b) + 1;
    }
    await repo.saveCategory(Category(id: widget.existing?.id ?? '', name: name.text.trim(), iconName: icon,
        imageUrl: image.text.trim(), order: order, hidden: hidden));
    if (mounted) Navigator.pop(context);
  }

  Future<void> _delete() async {
    final c = widget.existing!;
    final n = await ref.read(repoProvider).productCountIn(c.id);
    if (!mounted) return;
    if (n > 0) {
      toast(context, '"${c.name}" still has $n product(s). Move or delete them first, or hide the category.');
      return;
    }
    if (!await confirm(context, 'Delete category?', 'Delete "${c.name}"?')) return;
    await db.doc('categories/${c.id}').delete();
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => EditorScaffold(
        title: widget.existing == null ? 'Add category' : 'Edit category',
        saving: saving, onSave: _save,
        actions: [if (widget.existing != null) IconButton(icon: const Icon(Icons.delete_outline, color: AppColors.danger), onPressed: _delete)],
        children: [
          TextField(controller: name, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Category name')),
          gap,
          TextField(controller: image, decoration: const InputDecoration(labelText: 'Image link (optional)')),
          const SizedBox(height: 16),
          const Text('Icon', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final e in kCategoryIcons.entries) InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => setState(() => icon = e.key),
              child: Container(
                width: 48, height: 48,
                decoration: BoxDecoration(
                  color: icon == e.key ? AppColors.orange : AppColors.surface,
                  borderRadius: BorderRadius.circular(12)),
                child: Icon(e.value, color: icon == e.key ? Colors.white : AppColors.ink),
              ),
            ),
          ]),
          const SizedBox(height: 8),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Hidden from customers'), value: hidden,
              onChanged: (v) => setState(() => hidden = v)),
        ],
      );
}
