import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../shared/services/auth.dart';
import '../../shared/services/repo.dart';
import '../../shared/theme/app_theme.dart';
import '../widgets.dart';

const _roles = {'admin': 'Admin', 'manager': 'Order manager', 'rider': 'Delivery rider'};
Color _roleColor(String r) => r == 'admin' ? AppColors.orange : r == 'manager' ? AppColors.info : AppColors.success;

class StaffPage extends StatelessWidget {
  const StaffPage({super.key});
  @override
  Widget build(BuildContext context) {
    final me = auth.currentUser?.uid ?? '';
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(icon: const Icon(Icons.person_add_alt), label: const Text('Add staff'),
          onPressed: () => openEditor(context, (_) => const StaffEditor())),
      body: StreamBuilder(
        stream: db.collection('staff').snapshots(),
        builder: (_, s) => StreamBuilder(
          stream: db.collection('staffInvites').snapshots(),
          builder: (_, inv) {
            if (!s.hasData) return const Center(child: CircularProgressIndicator());
            final staff = s.data!.docs;
            final invites = inv.data?.docs ?? [];
            return AdminPage(children: [
              SectionCard(title: 'How to add staff', children: [
                const Text('Riders and order managers: tap "Add staff", choose "Invite by email". '
                    'They create an account with that email (rider app › My orders › Staff, or this admin site) and get access at once.\n\n'
                    'Another admin: they create an account and send you their user ID (shown on the login page after sign in); add it with "Add by user ID".'),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(child: Text('Your user ID: $me', style: const TextStyle(color: AppColors.muted, fontSize: 12.5))),
                  IconButton(icon: const Icon(Icons.copy, size: 18), onPressed: () {
                    Clipboard.setData(ClipboardData(text: me)); toast(context, 'Copied');
                  }),
                ]),
              ]),
              gap,
              for (final d in staff) Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(child: ListTile(
                  onTap: d.id == me ? null : () => openEditor(context, (_) => StaffEditor(uid: d.id, data: d.data())),
                  leading: CircleAvatar(backgroundColor: _roleColor('${d.data()['role']}').withValues(alpha: .12),
                      child: Icon(d.data()['role'] == 'rider' ? Icons.two_wheeler : Icons.person_outline, color: _roleColor('${d.data()['role']}'))),
                  title: Text('${d.data()['name'] ?? d.data()['email'] ?? d.id}${d.id == me ? ' (you)' : ''}',
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text([if ((d.data()['email'] ?? '').toString().isNotEmpty) d.data()['email'],
                    if ((d.data()['phone'] ?? '').toString().isNotEmpty) d.data()['phone'],
                    if (d.data()['active'] != true) 'inactive'].join(' · ')),
                  trailing: Pill(_roles[d.data()['role']] ?? '${d.data()['role']}', color: _roleColor('${d.data()['role']}')),
                )),
              ),
              if (invites.isNotEmpty) ...[
                const Padding(padding: EdgeInsets.fromLTRB(4, 12, 4, 8),
                    child: Text('Waiting to sign in', style: TextStyle(fontWeight: FontWeight.w800))),
                for (final d in invites) Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(child: ListTile(
                    leading: const CircleAvatar(child: Icon(Icons.mail_outline)),
                    title: Text(d.id),
                    subtitle: Text('${_roles[d.data()['role']] ?? d.data()['role']} · invite sent'),
                    trailing: IconButton(icon: const Icon(Icons.close), tooltip: 'Cancel invite', onPressed: () => d.reference.delete()),
                  )),
                ),
              ],
            ]);
          },
        ),
      ),
    );
  }
}

class StaffEditor extends StatefulWidget {
  final String? uid;
  final Map<String, dynamic>? data;
  const StaffEditor({super.key, this.uid, this.data});
  @override
  State<StaffEditor> createState() => _E();
}

class _E extends State<StaffEditor> {
  late bool editing = widget.uid != null;
  late String mode = editing ? 'uid' : 'email'; // email invite | uid
  late final name = TextEditingController(text: widget.data?['name']?.toString());
  late final phone = TextEditingController(text: widget.data?['phone']?.toString());
  late final email = TextEditingController(text: widget.data?['email']?.toString());
  late final uid = TextEditingController(text: widget.uid);
  late String role = (widget.data?['role'] ?? 'rider').toString();
  late bool active = widget.data?['active'] != false;
  bool saving = false;

  Future<void> _save() async {
    setState(() => saving = true);
    try {
      if (mode == 'email') {
        final e = email.text.trim().toLowerCase();
        if (!e.contains('@')) { toast(context, 'Enter a valid email'); return; }
        if (role == 'admin') { toast(context, 'Admins must be added by user ID'); return; }
        await db.doc('staffInvites/$e').set({'role': role, 'name': name.text.trim(), 'phone': phone.text.trim(),
            'invitedBy': auth.currentUser?.uid ?? '', 'createdAt': DateTime.now()});
        if (mounted) toast(context, 'Invite saved. Ask them to sign in with $e');
      } else {
        final id = uid.text.trim();
        if (id.length < 10) { toast(context, 'Paste the user ID'); return; }
        await db.doc('staff/$id').set({'role': role, 'active': active, 'name': name.text.trim(), 'phone': phone.text.trim(),
            'email': email.text.trim().toLowerCase()}, SetOptions(merge: true));
      }
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) toast(context, 'Could not save: $e');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => EditorScaffold(
        title: editing ? 'Edit staff' : 'Add staff',
        saving: saving, onSave: _save,
        actions: [if (editing) IconButton(icon: const Icon(Icons.delete_outline, color: AppColors.danger), onPressed: () async {
          if (!await confirm(context, 'Remove staff?', 'They lose staff access at once.', ok: 'Remove')) return;
          await db.doc('staff/${widget.uid}').delete();
          if (context.mounted) Navigator.pop(context);
        })],
        children: [
          if (!editing) ...[
            SegmentedButton<String>(
              segments: const [ButtonSegment(value: 'email', label: Text('Invite by email')), ButtonSegment(value: 'uid', label: Text('Add by user ID'))],
              selected: {mode}, onSelectionChanged: (v) => setState(() => mode = v.first)),
            gap,
          ],
          TextField(controller: name, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Name')),
          gap,
          TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone')),
          gap,
          TextField(controller: email, keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(labelText: mode == 'email' ? 'Email they will sign in with' : 'Email (optional)')),
          if (mode == 'uid') ...[
            gap,
            TextField(controller: uid, enabled: !editing, decoration: const InputDecoration(labelText: 'User ID')),
          ],
          const SizedBox(height: 16),
          const Text('Role', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          RadioGroup<String>(
            groupValue: role,
            onChanged: (v) => setState(() => role = v!),
            child: Column(children: [
              for (final r in _roles.entries)
                if (!(mode == 'email' && r.key == 'admin'))
                  RadioListTile<String>(contentPadding: EdgeInsets.zero, value: r.key, title: Text(r.value),
                      subtitle: Text(switch (r.key) {
                        'admin' => 'Everything, incl. cost prices and profit',
                        'manager' => 'Orders, products (no cost prices), customers',
                        _ => 'Only their own deliveries in the phone app',
                      })),
            ]),
          ),
          if (mode == 'uid') SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Active'), value: active,
              onChanged: (v) => setState(() => active = v)),
        ],
      );
}
