import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../engine/ledger_engine.dart';
import '../models/ledger_models.dart';
import '../state/app_state.dart';
import 'modals/transcript_receipt_dialog.dart';

class HistoryTreeScreen extends StatefulWidget {
  const HistoryTreeScreen({super.key});

  @override
  State<HistoryTreeScreen> createState() => _HistoryTreeScreenState();
}

class _HistoryTreeScreenState extends State<HistoryTreeScreen> {
  final Set<String> _expanded = {'neg:root', 'pos:root'};

  void _toggle(String key) {
    setState(() {
      if (_expanded.contains(key)) {
        _expanded.remove(key);
      } else {
        _expanded.add(key);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('History Tree', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
            Wrap(
              spacing: 6,
              children: [
                FilterChip(
                  label: Text('Expenses: ${state.treeIncludeExpenses ? "ON" : "OFF"}', style: const TextStyle(fontSize: 11)),
                  selected: state.treeIncludeExpenses,
                  onSelected: (v) {
                    state.treeIncludeExpenses = v;
                    state.notifyListeners();
                  },
                ),
                FilterChip(
                  label: Text('Cash: ${state.treeIncludeCash ? "ON" : "OFF"}', style: const TextStyle(fontSize: 11)),
                  selected: state.treeIncludeCash,
                  onSelected: (v) {
                    state.treeIncludeCash = v;
                    state.notifyListeners();
                  },
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        _buildNegativeTree(state),
        const SizedBox(height: 14),
        _buildPositiveTree(state),
      ],
    );
  }

  Widget _buildNegativeTree(AppState state) {
    double grandNegSum = 0;
    final tabWidgets = <Widget>[];

    for (final t in baseTabs) {
      if (t.id == 'expenses' && !state.treeIncludeExpenses) continue;
      if (t.id == 'cash' && !state.treeIncludeCash) continue;
      final accs = state.accountsForTab(t.id);
      double tabSum = 0;
      final negItems = <Map<String, dynamic>>[];

      for (final a in accs) {
        final bal = state.balanceOf(t.id, a.id);
        if (t.id == 'expenses') {
          if (!state.treeIncludeExpenses || bal.abs() == 0) continue;
          tabSum += bal.abs();
          negItems.add({'acc': a, 'bal': -bal.abs()});
        } else if (bal < 0) {
          tabSum += bal.abs();
          negItems.add({'acc': a, 'bal': bal});
        }
      }

      if (negItems.isNotEmpty) {
        grandNegSum += tabSum;
        final tabKey = 'neg:tab:${t.id}';
        final tabOpen = _expanded.contains(tabKey);
        tabWidgets.add(
          Column(
            children: [
              ListTile(
                dense: true,
                leading: Icon(tabOpen ? Icons.expand_more : Icons.chevron_right),
                title: Text(t.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                trailing: Text('- ${LedgerEngine.fmt(tabSum)}', style: const TextStyle(color: Color(0xFFE11D48), fontWeight: FontWeight.w800)),
                onTap: () => _toggle(tabKey),
              ),
              if (tabOpen)
                Padding(
                  padding: const EdgeInsets.only(left: 18),
                  child: Column(
                    children: negItems.map((it) {
                      final acc = it['acc'] as LedgerAccount;
                      final bal = it['bal'] as double;
                      final accKey = 'neg:acc:${t.id}:${acc.id}';
                      final accOpen = _expanded.contains(accKey);
                      final givenTxs = state.transactions
                          .where((tx) => tx.from.tabId == t.id && tx.from.accountId == acc.id)
                          .toList()
                          .reversed
                          .toList();
                      return Column(
                        children: [
                          ListTile(
                            dense: true,
                            leading: Icon(accOpen ? Icons.expand_more : Icons.chevron_right, size: 18),
                            title: Text(acc.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                            trailing: Text(LedgerEngine.fmt(bal), style: const TextStyle(color: Color(0xFFE11D48), fontWeight: FontWeight.w800)),
                            onTap: () => _toggle(accKey),
                          ),
                          if (accOpen)
                            Padding(
                              padding: const EdgeInsets.only(left: 18),
                              child: Column(
                                children: givenTxs.map((tx) {
                                  return ListTile(
                                    dense: true,
                                    title: Text(tx.toName, style: const TextStyle(fontSize: 12.5)),
                                    subtitle: Text('${tx.date}${tx.note.isNotEmpty ? " · ${tx.note}" : ""}', style: const TextStyle(fontSize: 11)),
                                    trailing: Text('- ${LedgerEngine.fmt(LedgerEngine.txSenderCut(tx))}', style: const TextStyle(color: Color(0xFFE11D48), fontWeight: FontWeight.w700)),
                                    onTap: () => showTranscriptDialog(context, tx),
                                  );
                                }).toList(),
                              ),
                            ),
                        ],
                      );
                    }).toList(),
                  ),
                ),
            ],
          ),
        );
      }
    }

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Negative Balance Tree', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                Text(grandNegSum > 0 ? '- ${LedgerEngine.fmt(grandNegSum)}' : '0', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Color(0xFFE11D48))),
              ],
            ),
            const Divider(),
            if (tabWidgets.isEmpty)
              const Padding(padding: EdgeInsets.all(12), child: Text('No negative balance accounts right now.'))
            else
              ...tabWidgets,
          ],
        ),
      ),
    );
  }

  Widget _buildPositiveTree(AppState state) {
    double grandPosSum = 0;
    final tabWidgets = <Widget>[];

    for (final t in baseTabs) {
      if (t.id == 'expenses') continue;
      if (t.id == 'cash' && !state.treeIncludeCash) continue;
      final accs = state.accountsForTab(t.id);
      double tabSum = 0;
      final posItems = <Map<String, dynamic>>[];

      for (final a in accs) {
        final bal = state.balanceOf(t.id, a.id);
        if (bal > 0) {
          tabSum += bal;
          posItems.add({'acc': a, 'bal': bal});
        }
      }

      if (posItems.isNotEmpty) {
        grandPosSum += tabSum;
        final tabKey = 'pos:tab:${t.id}';
        final tabOpen = _expanded.contains(tabKey);
        tabWidgets.add(
          Column(
            children: [
              ListTile(
                dense: true,
                leading: Icon(tabOpen ? Icons.expand_more : Icons.chevron_right),
                title: Text(t.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                trailing: Text('+ ${LedgerEngine.fmt(tabSum)}', style: const TextStyle(color: Color(0xFF10B981), fontWeight: FontWeight.w800)),
                onTap: () => _toggle(tabKey),
              ),
              if (tabOpen)
                Padding(
                  padding: const EdgeInsets.only(left: 18),
                  child: Column(
                    children: posItems.map((it) {
                      final acc = it['acc'] as LedgerAccount;
                      final bal = it['bal'] as double;
                      final accKey = 'pos:acc:${t.id}:${acc.id}';
                      final accOpen = _expanded.contains(accKey);
                      final lyingTxs = state.transactions
                          .where((tx) => (tx.to.tabId == t.id && tx.to.accountId == acc.id) || (tx.from.tabId == t.id && tx.from.accountId == acc.id))
                          .toList()
                          .reversed
                          .toList();
                      return Column(
                        children: [
                          ListTile(
                            dense: true,
                            leading: Icon(accOpen ? Icons.expand_more : Icons.chevron_right, size: 18),
                            title: Text(acc.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                            trailing: Text('+ ${LedgerEngine.fmt(bal)}', style: const TextStyle(color: Color(0xFF10B981), fontWeight: FontWeight.w800)),
                            onTap: () => _toggle(accKey),
                          ),
                          if (accOpen)
                            Padding(
                              padding: const EdgeInsets.only(left: 18),
                              child: Column(
                                children: lyingTxs.map((tx) {
                                  final isIn = tx.to.tabId == t.id && tx.to.accountId == acc.id;
                                  final amt = isIn ? LedgerEngine.txReceiverCredit(tx) : LedgerEngine.txSenderCut(tx);
                                  return ListTile(
                                    dense: true,
                                    title: Text(isIn ? 'From ${tx.fromName}' : 'To ${tx.toName}', style: const TextStyle(fontSize: 12.5)),
                                    subtitle: Text(tx.date, style: const TextStyle(fontSize: 11)),
                                    trailing: Text(
                                      '${isIn ? "+ " : "- "}${LedgerEngine.fmt(amt)}',
                                      style: TextStyle(color: isIn ? const Color(0xFF10B981) : const Color(0xFFE11D48), fontWeight: FontWeight.w700),
                                    ),
                                    onTap: () => showTranscriptDialog(context, tx),
                                  );
                                }).toList(),
                              ),
                            ),
                        ],
                      );
                    }).toList(),
                  ),
                ),
            ],
          ),
        );
      }
    }

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Positive Balance Tree', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                Text('+ ${LedgerEngine.fmt(grandPosSum)}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Color(0xFF10B981))),
              ],
            ),
            const Divider(),
            if (tabWidgets.isEmpty)
              const Padding(padding: EdgeInsets.all(12), child: Text('No positive balance accounts right now.'))
            else
              ...tabWidgets,
          ],
        ),
      ),
    );
  }
}
