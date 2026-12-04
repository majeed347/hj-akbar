import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../engine/ledger_engine.dart';
import '../../models/ledger_models.dart';
import '../../state/app_state.dart';
import 'transcript_receipt_dialog.dart';

Future<void> showSendMoneySheet(
  BuildContext context, {
  String? presetFromTab,
  String? presetFromAcc,
  String? presetToTab,
  String? presetToAcc,
  String? contextTabId,
}) async {
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _SendMoneySheet(
      presetFromTab: presetFromTab,
      presetFromAcc: presetFromAcc,
      presetToTab: presetToTab,
      presetToAcc: presetToAcc,
      contextTabId: contextTabId,
    ),
  );
}

class _SendMoneySheet extends StatefulWidget {
  final String? presetFromTab;
  final String? presetFromAcc;
  final String? presetToTab;
  final String? presetToAcc;
  final String? contextTabId;

  const _SendMoneySheet({
    this.presetFromTab,
    this.presetFromAcc,
    this.presetToTab,
    this.presetToAcc,
    this.contextTabId,
  });

  @override
  State<_SendMoneySheet> createState() => _SendMoneySheetState();
}

class _SendMoneySheetState extends State<_SendMoneySheet> {
  String? _fromTab;
  String? _fromAcc;
  String? _toTab;
  String? _toAcc;
  bool _lockFrom = false;

  final _amountCtrl = TextEditingController();
  final _commPctCtrl = TextEditingController();
  final _dateCtrl = TextEditingController(text: LedgerEngine.localDate());
  final _noteCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _fromTab = widget.presetFromTab ?? widget.contextTabId;
    _fromAcc = widget.presetFromAcc;
    _toTab = widget.presetToTab;
    _toAcc = widget.presetToAcc;
    _lockFrom = widget.contextTabId != null && widget.contextTabId!.isNotEmpty;
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _commPctCtrl.dispose();
    _dateCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Widget _balancePreviewRow({
    required String role,
    required String accountName,
    required double currentBalance,
    required double projectedChange,
    required bool showProjection,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$role · $accountName',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                Text('Current: ${LedgerEngine.fmt(currentBalance)}'),
              ],
            ),
          ),
          if (showProjection)
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  projectedChange < 0
                      ? 'Cut: -${LedgerEngine.fmt(projectedChange.abs())}'
                      : 'Credit: +${LedgerEngine.fmt(projectedChange)}',
                  style: TextStyle(
                    color: projectedChange < 0
                        ? const Color(0xFFE11D48)
                        : const Color(0xFF059669),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                    'After: ${LedgerEngine.fmt(currentBalance + projectedChange)}'),
              ],
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final fromAccounts = _fromTab == null
        ? <LedgerAccount>[]
        : state
            .accountsForTab(_fromTab!)
            .where((a) => _fromTab != 'employees' || a.active)
            .toList();
    final toAccounts = _toTab == null
        ? <LedgerAccount>[]
        : state
            .accountsForTab(_toTab!)
            .where((a) => _toTab != 'employees' || a.active)
            .toList();

    final orig = double.tryParse(_amountCtrl.text) ?? 0.0;
    final pct = _toTab == 'commission'
        ? (double.tryParse(_commPctCtrl.text) ?? 0.0)
        : 0.0;
    final commMoney = _toTab == 'commission' ? orig * (pct / 100.0) : 0.0;
    final myMoney = _toTab == 'commission'
        ? (orig - commMoney).clamp(0.0, double.infinity)
        : orig;
    final senderCut = orig;
    final receiverCredit = myMoney;
    final senderAccount = _fromTab == null || _fromAcc == null
        ? null
        : state.findAccount(_fromTab!, _fromAcc!);
    final receiverAccount = _toTab == null || _toAcc == null
        ? null
        : state.findAccount(_toTab!, _toAcc!);
    final senderBalance = senderAccount == null
        ? null
        : state.balanceOf(_fromTab!, senderAccount.id);
    final isCardSenderLocked =
        widget.presetFromAcc != null && senderAccount != null;
    final receiverBalance = receiverAccount == null
        ? null
        : state.balanceOf(_toTab!, receiverAccount.id);
    final showProjection = orig > 0;

    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _lockFrom && !isCardSenderLocked
                      ? 'Send Money — From ${tabDisplayName(_fromTab)}'
                      : 'Send Money',
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w800),
                ),
                if (_lockFrom && !isCardSenderLocked)
                  TextButton(
                      onPressed: () => setState(() => _lockFrom = false),
                      child: const Text('Unlock Tabs')),
              ],
            ),
            if (_lockFrom)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  senderAccount == null
                      ? 'Sender: select an account in ${tabDisplayName(_fromTab)}.'
                      : 'From: ${senderAccount.name} · ${tabDisplayName(_fromTab)}',
                  style: const TextStyle(
                      color: Color(0xFF1D4ED8), fontWeight: FontWeight.w700),
                ),
              ),
            if (!isCardSenderLocked) ...[
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: _fromTab,
                decoration: const InputDecoration(
                    labelText: 'From Tab (Sender)',
                    border: OutlineInputBorder()),
                items: baseTabs
                    .map((t) =>
                        DropdownMenuItem(value: t.id, child: Text(t.name)))
                    .toList(),
                onChanged: _lockFrom
                    ? null
                    : (v) => setState(() {
                          _fromTab = v;
                          _fromAcc = null;
                        }),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value:
                    fromAccounts.any((a) => a.id == _fromAcc) ? _fromAcc : null,
                decoration: const InputDecoration(
                    labelText: 'From Account (Sender)',
                    border: OutlineInputBorder()),
                items: fromAccounts
                    .map((a) => DropdownMenuItem(
                          value: a.id,
                          child: Text(
                              '${a.name} (Bal: ${LedgerEngine.fmt(state.balanceOf(_fromTab!, a.id))})'),
                        ))
                    .toList(),
                onChanged: (v) => setState(() => _fromAcc = v),
              ),
            ],
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              value: _toTab,
              decoration: const InputDecoration(
                  labelText: 'To Tab (Receiver)', border: OutlineInputBorder()),
              items: baseTabs
                  .map(
                      (t) => DropdownMenuItem(value: t.id, child: Text(t.name)))
                  .toList(),
              onChanged: (v) => setState(() {
                _toTab = v;
                _toAcc = null;
              }),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              value: toAccounts.any((a) => a.id == _toAcc) ? _toAcc : null,
              decoration: const InputDecoration(
                  labelText: 'To Account (Receiver)',
                  border: OutlineInputBorder()),
              items: toAccounts
                  .map((a) => DropdownMenuItem(
                        value: a.id,
                        child: Text(
                            '${a.name} (Bal: ${LedgerEngine.fmt(state.balanceOf(_toTab!, a.id))})'),
                      ))
                  .toList(),
              onChanged: (v) => setState(() => _toAcc = v),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _amountCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: _toTab == 'commission'
                    ? 'Original Amount (Cut from Sender) *'
                    : (_toTab == 'expenses'
                        ? 'Expense Amount *'
                        : 'Amount to Send *'),
                border: const OutlineInputBorder(),
              ),
            ),
            if (senderAccount != null || receiverAccount != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFCBD5E1)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('Balance Preview',
                        style: TextStyle(fontWeight: FontWeight.w800)),
                    if (senderAccount != null)
                      _balancePreviewRow(
                        role: 'Sender',
                        accountName: senderAccount.name,
                        currentBalance: senderBalance!,
                        projectedChange: -senderCut,
                        showProjection: showProjection,
                      ),
                    if (senderAccount != null && receiverAccount != null)
                      const Divider(height: 12),
                    if (receiverAccount != null)
                      _balancePreviewRow(
                        role: 'Receiver',
                        accountName: receiverAccount.name,
                        currentBalance: receiverBalance!,
                        projectedChange: receiverCredit,
                        showProjection: showProjection,
                      ),
                  ],
                ),
              ),
            ],
            if (_toTab == 'commission') ...[
              const SizedBox(height: 10),
              TextField(
                controller: _commPctCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Commission Percentage (%) *',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                    color: const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(8)),
                child: Column(
                  children: [
                    Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Cut from Sender:'),
                          Text('- ${LedgerEngine.fmt(orig)}')
                        ]),
                    Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Commission (${LedgerEngine.fmt(pct)}%):'),
                          Text(LedgerEngine.fmt(commMoney))
                        ]),
                    Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('My Money (Transferable):'),
                          Text('+ ${LedgerEngine.fmt(myMoney)}',
                              style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF059669)))
                        ]),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _dateCtrl,
                    decoration: const InputDecoration(
                        labelText: 'Date *', border: OutlineInputBorder()),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _noteCtrl,
                    decoration: const InputDecoration(
                        labelText: 'Note', border: OutlineInputBorder()),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: () async {
                if (_fromTab == null ||
                    _toTab == null ||
                    _fromAcc == null ||
                    _toAcc == null) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                      content:
                          Text('Select both Sender and Receiver accounts.')));
                  return;
                }
                if (_fromTab == _toTab && _fromAcc == _toAcc) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                      content: Text('Sender and Receiver must be different.')));
                  return;
                }
                if (orig <= 0) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                      content: Text('Amount must be greater than zero.')));
                  return;
                }
                if (_toTab == 'commission' && (pct < 0 || pct > 100)) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                      content: Text('Commission % must be 0–100.')));
                  return;
                }
                final fa = state.findAccount(_fromTab!, _fromAcc!)!;
                final ta = state.findAccount(_toTab!, _toAcc!)!;
                final now = DateTime.now();
                final details = <String, dynamic>{};
                if (_toTab == 'commission') {
                  details['Total (Original)'] = LedgerEngine.fmt(orig);
                  details['Commission %'] = '$pct%';
                  details['Commission % Amount (Non-Transferable)'] =
                      LedgerEngine.fmt(commMoney);
                  details['My Money (Transferable)'] =
                      LedgerEngine.fmt(myMoney);
                } else if (_toTab == 'myacc') {
                  details['Account'] = ta.name;
                  details['Amount'] = LedgerEngine.fmt(orig);
                } else if (_toTab == 'expenses') {
                  details['Expense Account'] = ta.name;
                  details['Amount'] = LedgerEngine.fmt(orig);
                } else if (_toTab == 'employees') {
                  final prev = state.balanceOf('employees', ta.id);
                  final after = prev + orig;
                  details['Employee'] = ta.name;
                  details['Monthly Salary Rate'] =
                      LedgerEngine.fmt(ta.monthlySalary);
                  details['Paid Amount'] = LedgerEngine.fmt(orig);
                  details['Status After Payment'] = after > 0
                      ? 'Advance Saved (+${LedgerEngine.fmt(after)})'
                      : (after < 0
                          ? 'Remaining Due (-${LedgerEngine.fmt(after.abs())})'
                          : 'Settled (0)');
                }

                final tx = LedgerTransaction(
                  id: generateUid(),
                  date: _dateCtrl.text.trim(),
                  time: DateFormat('h:mm:ss a').format(now),
                  timestamp: now.toIso8601String(),
                  from: TxEndpoint(tabId: _fromTab!, accountId: _fromAcc!),
                  to: TxEndpoint(tabId: _toTab!, accountId: _toAcc!),
                  fromName: fa.name,
                  toName: ta.name,
                  originalAmount: orig,
                  commissionPercent: pct,
                  commissionAmount: commMoney,
                  myMoney: myMoney,
                  deductedAmount: senderCut,
                  receiverCredited: receiverCredit,
                  amount: receiverCredit,
                  note: _noteCtrl.text.trim(),
                  type: _toTab == 'commission'
                      ? 'Commission Transfer'
                      : 'Transfer',
                  details: details,
                );

                final err = await state.addTransaction(tx);
                if (!context.mounted) return;
                if (err != null) {
                  ScaffoldMessenger.of(context)
                      .showSnackBar(SnackBar(content: Text(err)));
                  return;
                }
                Navigator.pop(context);
                await showTranscriptDialog(context, tx,
                    showSuccessBanner: true);
              },
              child: const Text('Confirm & Record Transaction'),
            ),
          ],
        ),
      ),
    );
  }
}
