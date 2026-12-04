import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../engine/ledger_engine.dart';
import '../models/ledger_models.dart';
import '../state/app_state.dart';
import 'modals/history_ledger_screen.dart';
import 'modals/send_money_sheet.dart';
import 'modals/special_action_sheets.dart';

class AccountTabScreen extends StatelessWidget {
  final TabMeta tab;
  const AccountTabScreen({super.key, required this.tab});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final canEdit = state.canEditTab(tab.id);
    final accs = state.accountsForTab(tab.id);
    final isEmpTab = tab.id == 'employees';
    final tabTxs = state.transactions.where((tx) => tx.to.tabId == tab.id || tx.from.tabId == tab.id).toList();

    final totalBal = accs.fold(0.0, (s, x) => s + state.balanceOf(tab.id, x.id));
    final incoming = state.transactions
        .where((x) => x.to.tabId == tab.id)
        .fold(0.0, (s, x) => s + LedgerEngine.txReceiverCredit(x));
    final outgoing = state.transactions
        .where((x) => x.from.tabId == tab.id)
        .fold(0.0, (s, x) => s + LedgerEngine.txSenderCut(x));

    final orderedAccs = isEmpTab
        ? [...accs.where((e) => e.active), ...accs.where((e) => !e.active)]
        : accs;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('TAB / ${tab.name.toUpperCase()}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF3B82F6))),
                  Text(tab.name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                ],
              ),
            ),
            if (canEdit)
              Wrap(
                spacing: 8,
                children: [
                  OutlinedButton(
                    onPressed: () => isEmpTab
                        ? showAddOrEditEmployeeSheet(context)
                        : showAddOrEditAccountSheet(context, tab.id),
                    child: Text(isEmpTab ? '+ Add Employee' : '+ Add Account'),
                  ),
                  FilledButton(
                    onPressed: () {
                      if (isEmpTab) {
                        final activeEmps = accs.where((e) => e.active).toList();
                        if (activeEmps.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('No active employees available to pay')),
                          );
                          return;
                        }
                        showPayEmployeeSheet(context, activeEmps.first);
                      } else {
                        showSendMoneySheet(context, presetFromTab: tab.id, contextTabId: tab.id);
                      }
                    },
                    child: Text(isEmpTab ? 'Pay Salary' : 'Send Money'),
                  ),
                ],
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (isEmpTab) ...[
          _empStatsGrid(state, accs, incoming),
          if (canEdit)
            Card(
              color: const Color(0xFFEFF6FF),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Active Salary Date: ${state.effectiveSimDate}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: Color(0xFF1E40AF))),
                          const Text('Test salary cycles or complete month forward', style: TextStyle(fontSize: 11, color: Color(0xFF1E40AF))),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: () => state.advanceEmployeeCycle(),
                      child: const Text('Next Month ->'),
                    ),
                    if (state.brand.simDate.isNotEmpty)
                      TextButton(
                        onPressed: () => state.resetEmployeeSimDate(),
                        child: const Text('Reset'),
                      ),
                  ],
                ),
              ),
            ),
        ] else
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            childAspectRatio: 2.3,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
            children: [
              _stat('ACCOUNTS', '${accs.length}'),
              _stat(tab.id == 'commission' ? 'TOTAL MY AMOUNT' : 'TAB BALANCE', LedgerEngine.fmt(totalBal)),
              _stat('TOTAL RECEIVED', LedgerEngine.fmt(incoming)),
              _stat(
                tab.id == 'supplier'
                    ? 'MEAT & OFFALS CUT'
                    : ((tab.id == 'transport' || tab.id == 'clearing') ? 'VEHICLE / SENT CUT' : 'TOTAL SENT'),
                LedgerEngine.fmt(outgoing),
              ),
            ],
          ),
        const SizedBox(height: 12),
        InkWell(
          onTap: () => openHistoryLedgerScreen(context, tabId: tab.id),
          borderRadius: BorderRadius.circular(16),
          child: Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  const Icon(Icons.list_alt, color: Color(0xFF2563EB)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${tab.name} — Full History & Transcripts', style: const TextStyle(fontWeight: FontWeight.w800)),
                        Text('${tabTxs.length} records · Tap for full table', style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B))),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (orderedAccs.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Center(child: Text('No accounts in ${tab.name} yet.')),
            ),
          )
        else
          ...orderedAccs.map((acc) => _accountCard(context, state, acc, canEdit)),
      ],
    );
  }

  Widget _empStatsGrid(AppState state, List<LedgerAccount> emps, double incoming) {
    final activeCount = emps.where((e) => e.active).length;
    final inactiveCount = emps.length - activeCount;
    final totalMonthly = emps.where((e) => e.active).fold(0.0, (s, e) => s + e.monthlySalary);
    final totalDue = emps.fold(0.0, (s, e) {
      final b = state.balanceOf('employees', e.id);
      return s + (b < 0 ? b.abs() : 0.0);
    });
    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 2,
      childAspectRatio: 2.3,
      crossAxisSpacing: 8,
      mainAxisSpacing: 8,
      children: [
        _stat('ACTIVE / HISTORY', '$activeCount Active · $inactiveCount Left'),
        _stat('MONTHLY PAYROLL', LedgerEngine.fmt(totalMonthly)),
        _stat('TOTAL SALARY DUE', totalDue > 0 ? '- ${LedgerEngine.fmt(totalDue)}' : '0'),
        _stat('TOTAL PAID OUT', LedgerEngine.fmt(incoming)),
      ],
    );
  }

  Widget _stat(String k, String v) => Card(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(k, style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: Color(0xFF64748B))),
              const SizedBox(height: 3),
              Text(v, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800), overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
      );

  Widget _accountCard(BuildContext context, AppState state, LedgerAccount acc, bool canEdit) {
    final bal = state.balanceOf(tab.id, acc.id);
    final isEmp = tab.id == 'employees';
    final isNeg = bal < 0;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: !acc.active && isEmp ? const BorderSide(color: Color(0xFFCBD5E1), width: 1.5) : BorderSide.none,
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => openHistoryLedgerScreen(context, tabId: tab.id, accountId: acc.id),
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(acc.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 2),
                        if (isEmp) ...[
                          Text(
                            'Monthly Salary: ${LedgerEngine.fmt(acc.monthlySalary)} · ${acc.active ? "Next: ${acc.nextDueDate}" : "Deactivated"}',
                            style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                          ),
                        ] else
                          Text(
                            tab.id == 'commission' ? 'My Amount (Transferable Balance)' : 'Tap card for full ledger table',
                            style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                          ),
                      ],
                    ),
                  ),
                  Text(
                    LedgerEngine.fmt(bal),
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: isNeg ? const Color(0xFFE11D48) : const Color(0xFF10B981),
                    ),
                  ),
                ],
              ),
              const Divider(height: 18),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  if (canEdit && !isEmp)
                    ElevatedButton(
                      onPressed: () => showSendMoneySheet(
                        context,
                        presetFromTab: tab.id,
                        presetFromAcc: acc.id,
                        contextTabId: tab.id,
                      ),
                      child: const Text('Send Money', style: TextStyle(fontSize: 11.5)),
                    ),
                  if (canEdit && tab.id == 'cash') ...[
                    FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: const Color(0xFF10B981)),
                      onPressed: () => showCashAddSheet(context, acc),
                      child: const Text('add', style: TextStyle(fontSize: 11.5)),
                    ),
                    FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: const Color(0xFFE11D48)),
                      onPressed: () => showCashConsumedSheet(context, acc),
                      child: const Text('consumed', style: TextStyle(fontSize: 11.5)),
                    ),
                  ],
                  if (canEdit && tab.id == 'commission')
                    FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: const Color(0xFFE11D48)),
                      onPressed: () => showCommissionCashSheet(context, acc),
                      child: const Text('cash', style: TextStyle(fontSize: 11.5)),
                    ),
                  if (canEdit && tab.id == 'parties')
                    FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: const Color(0xFF10B981)),
                      onPressed: () => showPartyAddSheet(context, acc),
                      child: const Text('add', style: TextStyle(fontSize: 11.5)),
                    ),
                  if (canEdit && tab.id == 'waste')
                    FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: const Color(0xFF10B981)),
                      onPressed: () => showWasteOffalsSheet(context, acc),
                      child: const Text('offals', style: TextStyle(fontSize: 11.5)),
                    ),
                  if (canEdit && tab.id == 'company')
                    FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: const Color(0xFFE11D48)),
                      onPressed: () => showCompanyProcessSheet(context, acc),
                      child: const Text('process', style: TextStyle(fontSize: 11.5)),
                    ),
                  if (canEdit && tab.id == 'supplier')
                    FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: const Color(0xFFE11D48)),
                      onPressed: () => showSendMeatSheet(context, acc),
                      child: const Text('Send Meat', style: TextStyle(fontSize: 11.5)),
                    ),
                  if (canEdit && (tab.id == 'transport' || tab.id == 'clearing'))
                    FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: const Color(0xFFE11D48)),
                      onPressed: () => showSendToVehicleSheet(context, acc, tab.id),
                      child: const Text('Send to Vehicle', style: TextStyle(fontSize: 11.5)),
                    ),
                  if (canEdit && isEmp) ...[
                    if (acc.active) ...[
                      FilledButton(
                        style: FilledButton.styleFrom(backgroundColor: const Color(0xFF10B981)),
                        onPressed: () => showPayEmployeeSheet(context, acc),
                        child: const Text('Pay Salary', style: TextStyle(fontSize: 11.5)),
                      ),
                      OutlinedButton(
                        onPressed: () => state.advanceEmployeeCycle(empId: acc.id),
                        child: const Text('Complete Month ->', style: TextStyle(fontSize: 11.5)),
                      ),
                    ],
                    OutlinedButton(
                      onPressed: () => state.toggleEmployeeActive(acc),
                      child: Text(acc.active ? 'Deactivate' : 'Activate', style: const TextStyle(fontSize: 11.5)),
                    ),
                  ],
                  OutlinedButton(
                    onPressed: () => openHistoryLedgerScreen(context, tabId: tab.id, accountId: acc.id),
                    child: const Text('Open Table', style: TextStyle(fontSize: 11.5)),
                  ),
                  if (canEdit) ...[
                    TextButton(
                      onPressed: () => isEmp
                          ? showAddOrEditEmployeeSheet(context, existing: acc)
                          : showAddOrEditAccountSheet(context, tab.id, existing: acc),
                      child: const Text('Edit', style: TextStyle(fontSize: 11.5)),
                    ),
                    TextButton(
                      onPressed: () async {
                        final ok = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: const Text('Delete Account'),
                            content: Text('Delete "${acc.name}"? Past transactions remain in history.'),
                            actions: [
                              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
                            ],
                          ),
                        );
                        if (ok == true) await state.deleteAccount(acc);
                      },
                      child: const Text('Del', style: TextStyle(fontSize: 11.5, color: Color(0xFFE11D48))),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
