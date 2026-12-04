import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../models/ledger_models.dart';
import '../state/app_state.dart';
import 'account_tab_screen.dart';
import 'history_tree_screen.dart';
import 'manage_users_screen.dart';
import 'overview_screen.dart';

class HomeShell extends StatelessWidget {
  const HomeShell({super.key});

  Future<void> _showNotifications(BuildContext context, AppState state) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        final items = state.notifications;
        if (items.isEmpty) {
          return const SafeArea(
            child: SizedBox(
              height: 160,
              child: Center(child: Text('No new notifications.')),
            ),
          );
        }
        return SafeArea(
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: items.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final item = items[index];
              return ListTile(
                leading: const Icon(Icons.notifications_active_outlined),
                title: Text(item.title),
                subtitle: Text(item.detail),
                onTap: () async {
                  await state.dismissNotification(item.id);
                  if (!sheetContext.mounted) return;
                  state.setActiveTab(item.tabId);
                  Navigator.pop(sheetContext);
                },
              );
            },
          ),
        );
      },
    );
  }

  Future<void> _pickLogo(BuildContext context, AppState state) async {
    if (!state.isAdmin) return;
    final picker = ImagePicker();
    final file =
        await picker.pickImage(source: ImageSource.gallery, maxWidth: 512);
    if (file == null) return;
    final bytes = await file.readAsBytes();
    final b64 = 'data:image/png;base64,${base64Encode(bytes)}';
    await state.updateBrandLogo(logoBase64: b64);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final visibleTabs = state.getVisibleNavigationTabs();
    final user = state.currentUser;

    Widget body;
    if (visibleTabs.isEmpty) {
      body = const Center(child: Text('No tabs assigned by Admin.'));
    } else if (state.activeTab == 'overview' && state.canViewTab('overview')) {
      body = const OverviewScreen();
    } else if (state.activeTab == 'history_tree' &&
        state.canViewTab('history_tree')) {
      body = const HistoryTreeScreen();
    } else if (state.activeTab == 'manage_users' && state.isAdmin) {
      body = const ManageUsersScreen();
    } else {
      final tab = baseTabs.firstWhere(
        (t) => t.id == state.activeTab,
        orElse: () => baseTabs.first,
      );
      body = AccountTabScreen(tab: tab);
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF6F8FC),
      appBar: AppBar(
        backgroundColor: const Color(0xFF111827),
        foregroundColor: Colors.white,
        title: Row(
          children: [
            const Expanded(
              child: Text(
                'HAJI ALI AKBAR enterprises',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
            ),
            InkWell(
              onTap: state.isOnline ? () => state.syncNow() : null,
              borderRadius: BorderRadius.circular(999),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: state.isOnline
                      ? const Color(0xFF065F46)
                      : const Color(0xFF9F1239),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      state.isSyncing
                          ? Icons.sync
                          : (state.isOnline
                              ? Icons.cloud_done
                              : Icons.cloud_off),
                      size: 14,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      state.isSyncing
                          ? 'Syncing'
                          : (state.isOnline
                              ? (state.pendingSyncCount > 0
                                  ? 'Sync (${state.pendingSyncCount})'
                                  : 'Online')
                              : 'Offline (${state.pendingSyncCount})'),
                      style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Notifications',
            onPressed: () => _showNotifications(context, state),
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                const Icon(Icons.notifications_outlined),
                if (state.unreadNotificationCount > 0)
                  Positioned(
                    right: -7,
                    top: -5,
                    child: Container(
                      constraints:
                          const BoxConstraints(minWidth: 17, minHeight: 17),
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: const BoxDecoration(
                        color: Color(0xFFEF4444),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Text(
                          state.unreadNotificationCount > 99
                              ? '99+'
                              : '${state.unreadNotificationCount}',
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
      drawer: Drawer(
        backgroundColor: const Color(0xFF111827),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        GestureDetector(
                          onTap: state.isAdmin
                              ? () => _pickLogo(context, state)
                              : null,
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: Colors.white10,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: Colors.white24),
                            ),
                            child: state.brand.logoBase64.isNotEmpty
                                ? ClipRRect(
                                    borderRadius: BorderRadius.circular(9),
                                    child: Image.memory(
                                      base64Decode(state.brand.logoBase64
                                          .split(',')
                                          .last),
                                      fit: BoxFit.contain,
                                    ),
                                  )
                                : const Center(
                                    child: Text('+ Logo',
                                        style: TextStyle(
                                            color: Colors.white70,
                                            fontSize: 10))),
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('HAJI ALI AKBAR',
                                  style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 15)),
                              Text('Smart Ledger & Transcripts',
                                  style: TextStyle(
                                      color: Color(0xFF94A3B8), fontSize: 11)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (state.isAdmin) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        children: [
                          ActionChip(
                            label: const Text('Upload Logo',
                                style: TextStyle(fontSize: 10)),
                            onPressed: () => _pickLogo(context, state),
                          ),
                          ActionChip(
                            label: Text('${state.brand.logoSize}px',
                                style: const TextStyle(fontSize: 10)),
                            onPressed: () => state.updateBrandLogo(
                                logoSize: state.brand.logoSize + 4),
                          ),
                          if (state.brand.logoBase64.isNotEmpty)
                            ActionChip(
                              label: const Text('Clear',
                                  style: TextStyle(fontSize: 10)),
                              onPressed: () =>
                                  state.updateBrandLogo(logoBase64: ''),
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white12),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  user != null
                                      ? '${user.name} (${user.phone})'
                                      : '',
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12.5),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  state.isAdmin
                                      ? 'ADMIN · FULL ACCESS'
                                      : 'USER · RESTRICTED',
                                  style: TextStyle(
                                    color: state.isAdmin
                                        ? const Color(0xFF93C5FD)
                                        : const Color(0xFF6EE7B7),
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: () async {
                              Navigator.pop(context);
                              await state.logout();
                            },
                            child: const Text('Logout',
                                style: TextStyle(color: Colors.white)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(color: Colors.white12, height: 1),
              Expanded(
                child: ListView(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  children: visibleTabs.map((t) {
                    final selected = state.activeTab == t.id;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 4),
                      decoration: BoxDecoration(
                        color: selected
                            ? const Color(0xFF2563EB)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: ListTile(
                        dense: true,
                        title: Text(
                          t.name,
                          style: TextStyle(
                            color: selected
                                ? Colors.white
                                : const Color(0xFFCBD5E1),
                            fontWeight:
                                selected ? FontWeight.w700 : FontWeight.w500,
                          ),
                        ),
                        onTap: () {
                          state.setActiveTab(t.id);
                          Navigator.pop(context);
                        },
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ),
      ),
      body: Column(
        children: [
          if (!state.isAdmin &&
              state.activeTab != 'manage_users' &&
              !state.canEditTab(state.activeTab))
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              color: const Color(0xFFFFF1F2),
              child: Text(
                'View-Only Access: Admin allowed you to see "${tabDisplayName(state.activeTab)}" only. Creating, editing, deleting, or sending from this tab is disabled.',
                style: const TextStyle(
                    color: Color(0xFF9F1239),
                    fontSize: 12,
                    fontWeight: FontWeight.w600),
              ),
            ),
          Expanded(child: body),
        ],
      ),
    );
  }
}
