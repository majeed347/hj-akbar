import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/ledger_models.dart';
import '../state/app_state.dart';

class ManageUsersScreen extends StatefulWidget {
  const ManageUsersScreen({super.key});

  @override
  State<ManageUsersScreen> createState() => _ManageUsersScreenState();
}

class _ManageUsersScreenState extends State<ManageUsersScreen> {
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  String? _editingUserId;
  bool _saving = false;
  late Map<String, String> _perms;

  @override
  void initState() {
    super.initState();
    _resetPerms('view');
  }

  void _resetPerms(String preset) {
    _perms = {for (final t in controllableTabs) t.id: preset};
  }

  void _startEdit(AppUser u) {
    setState(() {
      _editingUserId = u.id;
      _nameCtrl.text = u.name;
      _phoneCtrl.text = u.phone;
      _passCtrl.text = '';
      _perms = {
        for (final t in controllableTabs) t.id: u.permissions[t.id] ?? 'view',
      };
    });
  }

  void _cancelEdit() {
    setState(() {
      _editingUserId = null;
      _nameCtrl.clear();
      _phoneCtrl.clear();
      _passCtrl.clear();
      _resetPerms('view');
    });
  }

  Future<void> _saveUser(AppState state) async {
    if (_saving) return;
    final isEditing = _editingUserId != null;
    final name = _nameCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();
    final pass = _passCtrl.text.trim();
    if (name.isEmpty || phone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Name and Phone Number are required.')));
      return;
    }
    if (_editingUserId == null && pass.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content:
              Text('Password (min 6 characters) is required for new users.')));
      return;
    }

    setState(() => _saving = true);
    try {
      final err = await state.saveManagedUser(
        existingId: _editingUserId,
        name: name,
        phone: phone,
        password: pass,
        permissions: Map<String, String>.from(_perms),
      );
      if (!mounted) return;
      if (err != null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(err)));
      } else {
        _cancelEdit();
        final action = isEditing ? 'updated' : 'created';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('User "$name" $action successfully.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    if (!state.isAdmin) {
      return const Center(child: Text('Only Admin can access Manage Users.'));
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('ADMINISTRATION / MANAGE USERS',
            style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Color(0xFF3B82F6))),
        const Text('Manage Users & Tab Permissions',
            style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
        const SizedBox(height: 12),
        Card(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _editingUserId == null
                          ? 'Create New User Account'
                          : 'Edit User Access & Details',
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                    if (_editingUserId != null)
                      TextButton(
                          onPressed: _cancelEdit,
                          child: const Text('Cancel Edit')),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  children: [
                    OutlinedButton(
                        onPressed: () => setState(() => _resetPerms('edit')),
                        child: const Text('Set All: Edit')),
                    OutlinedButton(
                        onPressed: () => setState(() => _resetPerms('view')),
                        child: const Text('Set All: View')),
                    OutlinedButton(
                        onPressed: () => setState(() => _resetPerms('hide')),
                        child: const Text('Set All: Hide')),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(
                      labelText: 'User Name *', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _phoneCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Phone Number *',
                      border: OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _passCtrl,
                  decoration: InputDecoration(
                    labelText: _editingUserId == null
                        ? 'Password (min 6 chars) *'
                        : 'New Password (leave blank to keep current)',
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                    'Tab Access Control (Cannot See / Can See Only / Can Edit)',
                    style:
                        TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                const SizedBox(height: 8),
                ...controllableTabs.map((t) {
                  final mode = _perms[t.id] ?? 'view';
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Expanded(
                            child: Text(t.name,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13))),
                        SegmentedButton<String>(
                          segments: const [
                            ButtonSegment(
                                value: 'hide',
                                label: Text('Hide',
                                    style: TextStyle(fontSize: 11))),
                            ButtonSegment(
                                value: 'view',
                                label: Text('View',
                                    style: TextStyle(fontSize: 11))),
                            ButtonSegment(
                                value: 'edit',
                                label: Text('Edit',
                                    style: TextStyle(fontSize: 11))),
                          ],
                          selected: {mode},
                          onSelectionChanged: (sel) =>
                              setState(() => _perms[t.id] = sel.first),
                        ),
                      ],
                    ),
                  );
                }),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF10B981)),
                    onPressed: _saving ? null : () => _saveUser(state),
                    child: Text(_editingUserId == null
                        ? '+ Create User Account'
                        : 'Update User & Access'),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text('Created User Accounts (${state.managedUsers.length})',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        ...state.managedUsers.map((u) {
          final editTabs = controllableTabs
              .where((t) => u.permissions[t.id] == 'edit')
              .map((t) => t.name)
              .toList();
          final viewTabs = controllableTabs
              .where((t) => (u.permissions[t.id] ?? 'view') == 'view')
              .map((t) => t.name)
              .toList();
          final hideTabs = controllableTabs
              .where((t) => u.permissions[t.id] == 'hide')
              .map((t) => t.name)
              .toList();
          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(u.name,
                              style: const TextStyle(
                                  fontSize: 15.5, fontWeight: FontWeight.w800)),
                          Text(
                              'Phone: ${u.phone} · Password: Protected (Argon2)',
                              style: const TextStyle(
                                  fontSize: 11.5, color: Color(0xFF64748B))),
                        ],
                      ),
                      Chip(
                        label: Text(u.active ? 'Active' : 'Disabled',
                            style: const TextStyle(fontSize: 11)),
                        backgroundColor: u.active
                            ? const Color(0xFFECFDF5)
                            : const Color(0xFFFFF1F2),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                      'Can Edit (${editTabs.length}): ${editTabs.isEmpty ? "None" : editTabs.join(", ")}',
                      style: const TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFF047857),
                          fontWeight: FontWeight.w600)),
                  Text(
                      'Can See Only (${viewTabs.length}): ${viewTabs.isEmpty ? "None" : viewTabs.join(", ")}',
                      style: const TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFF1D4ED8),
                          fontWeight: FontWeight.w600)),
                  Text(
                      'Cannot See (${hideTabs.length}): ${hideTabs.isEmpty ? "None" : hideTabs.join(", ")}',
                      style: const TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFFBE123C),
                          fontWeight: FontWeight.w600)),
                  const Divider(),
                  Wrap(
                    spacing: 8,
                    children: [
                      FilledButton(
                          onPressed: () => _startEdit(u),
                          child: const Text('Edit Access & Details',
                              style: TextStyle(fontSize: 11.5))),
                      OutlinedButton(
                        onPressed: () => state.toggleManagedUserActive(u.id),
                        child: Text(u.active ? 'Disable' : 'Enable',
                            style: const TextStyle(fontSize: 11.5)),
                      ),
                      TextButton(
                        onPressed: () => state.deleteManagedUser(u.id),
                        child: const Text('Delete',
                            style: TextStyle(
                                fontSize: 11.5, color: Color(0xFFE11D48))),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}
