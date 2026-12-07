import 'package:flutter/material.dart';
import '../shared/theme/app_theme.dart';

bool isNarrow(BuildContext c) => MediaQuery.sizeOf(c).width < 760;

/// Page body with max width + padding that suits phones and desktops.
class AdminPage extends StatelessWidget {
  final List<Widget> children;
  final Widget? header;
  final EdgeInsets? padding;
  const AdminPage({super.key, required this.children, this.header, this.padding});
  @override
  Widget build(BuildContext context) {
    final pad = isNarrow(context) ? 12.0 : 24.0;
    return ListView(
      padding: padding ?? EdgeInsets.fromLTRB(pad, pad, pad, 96),
      children: [
        Center(child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (header != null) ...[header!, const SizedBox(height: 12)],
            ...children,
          ]),
        )),
      ],
    );
  }
}

class SectionCard extends StatelessWidget {
  final String? title, subtitle;
  final List<Widget> children;
  final Widget? trailing;
  const SectionCard({super.key, this.title, this.subtitle, required this.children, this.trailing});
  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (title != null) Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title!, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                if (subtitle != null) Padding(padding: const EdgeInsets.only(top: 2),
                    child: Text(subtitle!, style: const TextStyle(color: AppColors.muted, fontSize: 13))),
              ])),
              if (trailing != null) trailing!,
            ]),
            if (title != null) const SizedBox(height: 14),
            ...children,
          ]),
        ),
      );
}

class StatCard extends StatelessWidget {
  final String label, value;
  final IconData icon;
  final Color color;
  final String? note;
  const StatCard({super.key, required this.label, required this.value, required this.icon, this.color = AppColors.orange, this.note});
  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              Container(padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(color: color.withValues(alpha: .12), borderRadius: BorderRadius.circular(10)),
                  child: Icon(icon, size: 18, color: color)),
              const SizedBox(width: 8),
              Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.muted, fontSize: 13, fontWeight: FontWeight.w600))),
            ]),
            const SizedBox(height: 10),
            FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft,
                child: Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.ink))),
            if (note != null) Text(note!, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: AppColors.muted, fontSize: 12)),
          ]),
        ),
      );
}

/// Responsive grid of fixed-height tiles: 2 per row on phones, up to 4 on desktop.
class TileGrid extends StatelessWidget {
  final List<Widget> children;
  final double height;
  const TileGrid({super.key, required this.children, this.height = 112});
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, c) {
        final cols = c.maxWidth > 900 ? 4 : (c.maxWidth > 560 ? 3 : 2);
        return GridView.count(
          crossAxisCount: cols, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: (c.maxWidth / cols) / height,
          children: children,
        );
      });
}

class Pill extends StatelessWidget {
  final String text;
  final Color color;
  const Pill(this.text, {super.key, this.color = AppColors.orange});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: color.withValues(alpha: .12), borderRadius: BorderRadius.circular(20)),
        child: Text(text, style: TextStyle(color: color, fontSize: 11.5, fontWeight: FontWeight.w700)),
      );
}

Future<bool> confirm(BuildContext context, String title, String message, {String ok = 'Delete', bool danger = true}) async =>
    await showDialog<bool>(context: context, builder: (c) => AlertDialog(
      title: Text(title), content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        FilledButton(
          style: danger ? FilledButton.styleFrom(backgroundColor: AppColors.danger) : null,
          onPressed: () => Navigator.pop(c, true), child: Text(ok)),
      ],
    )) ?? false;

void toast(BuildContext context, String m) =>
    ScaffoldMessenger.of(context)..hideCurrentSnackBar()..showSnackBar(SnackBar(content: Text(m)));

/// Opens a full-screen form on phones, a dialog on wide screens.
Future<T?> openEditor<T>(BuildContext context, Widget Function(BuildContext) builder) {
  if (isNarrow(context)) {
    return Navigator.of(context).push<T>(MaterialPageRoute(fullscreenDialog: true, builder: builder));
  }
  return showDialog<T>(context: context, builder: (c) => Dialog(
    insetPadding: const EdgeInsets.all(24),
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 620, maxHeight: 820), child: builder(c)),
  ));
}

/// Standard editor scaffold used inside [openEditor].
class EditorScaffold extends StatelessWidget {
  final String title;
  final List<Widget> children;
  final VoidCallback? onSave;
  final bool saving;
  final List<Widget>? actions;
  const EditorScaffold({super.key, required this.title, required this.children, this.onSave, this.saving = false, this.actions});
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(title: Text(title), leading: IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
            actions: actions),
        body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: children),
        bottomNavigationBar: SafeArea(child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton(
            onPressed: saving ? null : onSave,
            child: saving ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                : const Text('Save')),
        )),
      );
}

const gap = SizedBox(height: 12);
