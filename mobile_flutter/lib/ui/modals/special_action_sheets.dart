import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../engine/ledger_engine.dart';
import '../../models/ledger_models.dart';
import '../../state/app_state.dart';
import 'transcript_receipt_dialog.dart';

Future<void> showAddOrEditAccountSheet(BuildContext context, String tabId,
    {LedgerAccount? existing}) async {
  final state = context.read<AppState>();
  await showDialog<void>(
    context: context,
    builder: (_) => _AccountEditorDialog(
      state: state,
      tabId: tabId,
      existing: existing,
    ),
  );
}

class _AccountEditorDialog extends StatefulWidget {
  final AppState state;
  final String tabId;
  final LedgerAccount? existing;

  const _AccountEditorDialog({
    required this.state,
    required this.tabId,
    this.existing,
  });

  @override
  State<_AccountEditorDialog> createState() => _AccountEditorDialogState();
}

class _AccountEditorDialogState extends State<_AccountEditorDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _openCtrl;
  bool _isSaving = false;

  bool get _isIrani => widget.tabId == 'parties';

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.existing?.name ?? '');
    _openCtrl = TextEditingController(
        text: widget.existing != null ? '${widget.existing!.opening}' : '0');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _openCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_isSaving) return;
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Account name is required.')),
      );
      return;
    }

    final opening = double.tryParse(_openCtrl.text) ?? 0.0;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _isSaving = true);
    var dialogClosing = false;
    try {
      String? error;
      final existing = widget.existing;
      if (existing != null) {
        if (!widget.state.canEditTab(widget.tabId)) {
          error = 'Access Denied: View-only permission.';
        } else {
          existing.name = name;
          existing.opening = opening;
          error = await widget.state.updateAccount(existing);
        }
      } else {
        error = await widget.state.addAccount(LedgerAccount(
          id: generateUid(),
          tabId: widget.tabId,
          name: name,
          opening: _isIrani ? 0 : opening,
        ));
      }

      if (error != null) {
        if (mounted) messenger.showSnackBar(SnackBar(content: Text(error)));
        return;
      }
      if (!mounted) return;

      final itemType = _isIrani ? 'Party' : 'Account';
      final action = existing == null ? 'added to' : 'updated in';
      dialogClosing = true;
      Navigator.of(context).pop();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
              '$itemType "$name" $action ${tabDisplayName(widget.tabId)}.'),
        ),
      );
    } finally {
      if (mounted && !dialogClosing) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    return AlertDialog(
      title: Text(existing != null
          ? 'Edit ${existing.name}'
          : (_isIrani ? 'Add Irani Party' : 'Add Account')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _nameCtrl,
            decoration: InputDecoration(
                labelText: _isIrani ? 'Irani Party Name *' : 'Account Name *'),
          ),
          if (!_isIrani || existing != null)
            TextField(
              controller: _openCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                  decimal: true, signed: true),
              decoration: const InputDecoration(labelText: 'Opening Balance'),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _isSaving ? null : _save,
          child: _isSaving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Save'),
        ),
      ],
    );
  }
}

Future<void> showAddOrEditEmployeeSheet(BuildContext context,
    {LedgerAccount? existing}) async {
  final state = context.read<AppState>();
  final today = state.effectiveSimDate;
  final nameCtrl = TextEditingController(text: existing?.name ?? '');
  final salCtrl = TextEditingController(
      text: existing != null ? '${existing.monthlySalary}' : '');
  final startCtrl = TextEditingController(text: existing?.startDate ?? today);
  final payDayCtrl = TextEditingController(
      text: '${existing?.payDay ?? LedgerEngine.parseYMD(today).day}');
  final durValCtrl =
      TextEditingController(text: '${existing?.durationValue ?? 1}');
  String unit = existing?.durationUnit ?? 'month';
  String initialMode = 'upcoming';
  var isSaving = false;

  await showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) => AlertDialog(
        title:
            Text(existing != null ? 'Edit ${existing.name}' : 'Add Employee'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                  controller: nameCtrl,
                  decoration:
                      const InputDecoration(labelText: 'Employee Name *')),
              TextField(
                  controller: salCtrl,
                  keyboardType: TextInputType.number,
                  decoration:
                      const InputDecoration(labelText: 'Monthly Salary *')),
              TextField(
                  controller: startCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Start Date (YYYY-MM-DD)')),
              TextField(
                  controller: payDayCtrl,
                  keyboardType: TextInputType.number,
                  decoration:
                      const InputDecoration(labelText: 'Pay Day (1–31)')),
              DropdownButtonFormField<String>(
                value: unit,
                decoration: const InputDecoration(labelText: 'Duration Unit'),
                items: const [
                  DropdownMenuItem(value: 'month', child: Text('Month(s)')),
                  DropdownMenuItem(value: 'days', child: Text('Day(s)'))
                ],
                onChanged: (v) => setS(() => unit = v ?? 'month'),
              ),
              TextField(
                  controller: durValCtrl,
                  keyboardType: TextInputType.number,
                  decoration:
                      const InputDecoration(labelText: 'Duration Every')),
              if (existing == null)
                DropdownButtonFormField<String>(
                  value: initialMode,
                  decoration:
                      const InputDecoration(labelText: 'Initial Status'),
                  items: const [
                    DropdownMenuItem(
                        value: 'upcoming', child: Text('Starts Active')),
                    DropdownMenuItem(
                        value: 'due_now',
                        child: Text('First Month Due Immediately')),
                  ],
                  onChanged: (v) => setS(() => initialMode = v ?? 'upcoming'),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: isSaving ? null : () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: isSaving
                ? null
                : () async {
                    if (isSaving) return;
                    final name = nameCtrl.text.trim();
                    final sal = double.tryParse(salCtrl.text) ?? 0.0;
                    if (name.isEmpty || sal <= 0) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content: Text(
                                'Employee name and valid salary are required.')),
                      );
                      return;
                    }
                    final start = startCtrl.text.trim().isEmpty
                        ? today
                        : startCtrl.text.trim();
                    final payDay =
                        (int.tryParse(payDayCtrl.text) ?? 1).clamp(1, 31);
                    final durVal =
                        (int.tryParse(durValCtrl.text) ?? 1).clamp(1, 365);

                    setS(() => isSaving = true);
                    try {
                      String? error;
                      if (existing != null) {
                        existing.name = name;
                        existing.monthlySalary = sal;
                        existing.payDay = payDay;
                        existing.durationUnit = unit;
                        existing.durationValue = durVal;
                        error = await state.updateAccount(existing);
                      } else {
                        final nextDue = initialMode == 'due_now'
                            ? start
                            : LedgerEngine.addCycleDuration(start,
                                unit: unit, count: durVal, payDay: payDay);
                        error = await state.addAccount(LedgerAccount(
                          id: generateUid(),
                          tabId: 'employees',
                          name: name,
                          monthlySalary: sal,
                          startDate: start,
                          payDay: payDay,
                          durationUnit: unit,
                          durationValue: durVal,
                          nextDueDate: nextDue,
                        ));
                      }
                      if (error != null) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(error)),
                          );
                        }
                        return;
                      }
                      if (!ctx.mounted) return;
                      Navigator.pop(ctx);
                      if (context.mounted) {
                        final action = existing == null ? 'added' : 'updated';
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                              content: Text(
                                  'Employee "$name" $action successfully.')),
                        );
                      }
                    } finally {
                      if (ctx.mounted) setS(() => isSaving = false);
                    }
                  },
            child: isSaving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Save'),
          ),
        ],
      ),
    ),
  );
}

Future<void> showPayEmployeeSheet(
    BuildContext context, LedgerAccount emp) async {
  final state = context.read<AppState>();
  final sum =
      LedgerEngine.getEmployeeSummary(emp, state.accounts, state.transactions);
  final defaultPay = sum.salaryOwed > 0 ? sum.salaryOwed : sum.monthlySalary;
  String? fromTab = 'cash';
  String? fromAcc = state.accountsForTab('cash').firstOrNull?.id;
  final amtCtrl =
      TextEditingController(text: defaultPay > 0 ? '$defaultPay' : '');
  final noteCtrl = TextEditingController();

  await showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) {
        final fromList = fromTab == null
            ? <LedgerAccount>[]
            : state.accountsForTab(fromTab!);
        return AlertDialog(
          title: Text('Pay Salary — ${emp.name}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  value: fromTab,
                  decoration: const InputDecoration(labelText: 'Pay From Tab'),
                  items: baseTabs
                      .map((t) =>
                          DropdownMenuItem(value: t.id, child: Text(t.name)))
                      .toList(),
                  onChanged: (v) => setS(() {
                    fromTab = v;
                    fromAcc = null;
                  }),
                ),
                DropdownButtonFormField<String>(
                  value: fromList.any((a) => a.id == fromAcc) ? fromAcc : null,
                  decoration:
                      const InputDecoration(labelText: 'Pay From Account'),
                  items: fromList
                      .map((a) =>
                          DropdownMenuItem(value: a.id, child: Text(a.name)))
                      .toList(),
                  onChanged: (v) => setS(() => fromAcc = v),
                ),
                TextField(
                    controller: amtCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Amount *')),
                TextField(
                    controller: noteCtrl,
                    decoration: const InputDecoration(labelText: 'Note')),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel')),
            FilledButton(
              onPressed: () async {
                final amt = double.tryParse(amtCtrl.text) ?? 0.0;
                if (fromTab == null || fromAcc == null || amt <= 0) return;
                final fa = state.findAccount(fromTab!, fromAcc!)!;
                final afterBal = sum.netBal + amt;
                final now = DateTime.now();
                final tx = LedgerTransaction(
                  id: generateUid(),
                  date: state.effectiveSimDate,
                  time: DateFormat('h:mm:ss a').format(now),
                  timestamp: now.toIso8601String(),
                  from: TxEndpoint(tabId: fromTab!, accountId: fromAcc!),
                  to: TxEndpoint(tabId: 'employees', accountId: emp.id),
                  fromName: fa.name,
                  toName: emp.name,
                  originalAmount: amt,
                  myMoney: amt,
                  deductedAmount: amt,
                  receiverCredited: amt,
                  amount: amt,
                  note: noteCtrl.text.trim(),
                  type: 'Salary Payment',
                  details: {
                    'Employee': emp.name,
                    'Monthly Salary Rate': LedgerEngine.fmt(emp.monthlySalary),
                    'Paid Amount': LedgerEngine.fmt(amt),
                    'Status After Payment': afterBal > 0
                        ? 'Advance Saved (+${LedgerEngine.fmt(afterBal)})'
                        : (afterBal < 0
                            ? 'Remaining Due (-${LedgerEngine.fmt(afterBal.abs())})'
                            : 'Settled (0)'),
                  },
                );
                await state.addTransaction(tx);
                if (ctx.mounted) Navigator.pop(ctx);
                if (context.mounted)
                  await showTranscriptDialog(context, tx,
                      showSuccessBanner: true);
              },
              child: const Text('Pay Salary'),
            ),
          ],
        );
      },
    ),
  );
}

Future<void> showSendMeatSheet(BuildContext context, LedgerAccount sup) async {
  final state = context.read<AppState>();
  final rateCtrl = TextEditingController();
  final weightCtrl = TextEditingController();
  final oRateCtrl = TextEditingController();
  final oCountCtrl = TextEditingController();
  final noteCtrl = TextEditingController();

  await showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Send Meat — ${sup.name}'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                controller: rateCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Per kg Rate *')),
            TextField(
                controller: weightCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Weight (kg) *')),
            TextField(
                controller: oRateCtrl,
                keyboardType: TextInputType.number,
                decoration:
                    const InputDecoration(labelText: 'Per Offal Rate *')),
            TextField(
                controller: oCountCtrl,
                keyboardType: TextInputType.number,
                decoration:
                    const InputDecoration(labelText: 'Number of Offals *')),
            TextField(
                controller: noteCtrl,
                decoration: const InputDecoration(labelText: 'Note')),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(
          onPressed: () async {
            final r = double.tryParse(rateCtrl.text) ?? 0.0;
            final w = double.tryParse(weightCtrl.text) ?? 0.0;
            final or = double.tryParse(oRateCtrl.text) ?? 0.0;
            final oc = double.tryParse(oCountCtrl.text) ?? 0.0;
            final kgTot = r * w;
            final offTot = or * oc;
            final sumTot = kgTot + offTot;
            if (sumTot <= 0) return;
            final now = DateTime.now();
            final tx = LedgerTransaction(
              id: generateUid(),
              date: LedgerEngine.localDate(),
              time: DateFormat('h:mm:ss a').format(now),
              timestamp: now.toIso8601String(),
              from: TxEndpoint(tabId: 'supplier', accountId: sup.id),
              to: const TxEndpoint(
                  tabId: 'meat_supply', accountId: 'meat_deduction'),
              fromName: sup.name,
              toName: 'Meat & Offals (Deducted)',
              originalAmount: sumTot,
              myMoney: sumTot,
              deductedAmount: sumTot,
              receiverCredited: sumTot,
              amount: sumTot,
              note: noteCtrl.text.trim(),
              type: 'Meat Purchase',
              details: {
                'Per kg Rate': LedgerEngine.fmt(r),
                'Weight (kg)': LedgerEngine.fmt(w),
                'Per kg Total': LedgerEngine.fmt(kgTot),
                'Per Offal Rate': LedgerEngine.fmt(or),
                'Number of Offals': LedgerEngine.fmt(oc),
                'Offals Total': LedgerEngine.fmt(offTot),
                'Combined Sum Deducted': LedgerEngine.fmt(sumTot),
              },
            );
            await state.addTransaction(tx);
            if (ctx.mounted) Navigator.pop(ctx);
            if (context.mounted)
              await showTranscriptDialog(context, tx, showSuccessBanner: true);
          },
          child: const Text('Confirm & Cut Sum'),
        ),
      ],
    ),
  );
}

Future<void> showSendToVehicleSheet(
    BuildContext context, LedgerAccount acc, String tabId) async {
  final state = context.read<AppState>();
  final vehCtrl = TextEditingController();
  final priceCtrl = TextEditingController();
  final noteCtrl = TextEditingController();

  await showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Send to Vehicle — ${acc.name}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
              controller: vehCtrl,
              decoration: const InputDecoration(labelText: 'Vehicle Number *')),
          TextField(
              controller: priceCtrl,
              keyboardType: TextInputType.number,
              decoration:
                  const InputDecoration(labelText: 'Per Container Price *')),
          TextField(
              controller: noteCtrl,
              decoration: const InputDecoration(labelText: 'Note')),
        ],
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(
          onPressed: () async {
            final v = vehCtrl.text.trim();
            final p = double.tryParse(priceCtrl.text) ?? 0.0;
            if (v.isEmpty || p <= 0) return;
            final now = DateTime.now();
            final tx = LedgerTransaction(
              id: generateUid(),
              date: LedgerEngine.localDate(),
              time: DateFormat('h:mm:ss a').format(now),
              timestamp: now.toIso8601String(),
              from: TxEndpoint(tabId: tabId, accountId: acc.id),
              to: TxEndpoint(tabId: 'vehicle_dispatch', accountId: v),
              fromName: acc.name,
              toName: 'Vehicle: $v',
              originalAmount: p,
              myMoney: p,
              deductedAmount: p,
              receiverCredited: p,
              amount: p,
              note: noteCtrl.text.trim(),
              type: 'Vehicle Dispatch',
              details: {
                'Vehicle Number': v,
                'Per Container Price': LedgerEngine.fmt(p)
              },
            );
            await state.addTransaction(tx);
            if (ctx.mounted) Navigator.pop(ctx);
            if (context.mounted)
              await showTranscriptDialog(context, tx, showSuccessBanner: true);
          },
          child: const Text('Send to Vehicle'),
        ),
      ],
    ),
  );
}

Future<void> showCompanyProcessSheet(
    BuildContext context, LedgerAccount cmp) async {
  final state = context.read<AppState>();
  final rateCtrl = TextEditingController();
  final kgCtrl = TextEditingController();
  final addCtrl = TextEditingController(text: '0');
  final noteCtrl = TextEditingController();

  await showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Process — ${cmp.name}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
              controller: rateCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Per kg *')),
          TextField(
              controller: kgCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'kg *')),
          TextField(
              controller: addCtrl,
              keyboardType: TextInputType.number,
              decoration:
                  const InputDecoration(labelText: 'Additional Amount')),
          TextField(
              controller: noteCtrl,
              decoration: const InputDecoration(labelText: 'Note')),
        ],
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(
          onPressed: () async {
            final r = double.tryParse(rateCtrl.text) ?? 0.0;
            final k = double.tryParse(kgCtrl.text) ?? 0.0;
            final add = double.tryParse(addCtrl.text) ?? 0.0;
            final sub = r * k;
            final tot = sub + add;
            if (tot <= 0) return;
            final now = DateTime.now();
            final tx = LedgerTransaction(
              id: generateUid(),
              date: LedgerEngine.localDate(),
              time: DateFormat('h:mm:ss a').format(now),
              timestamp: now.toIso8601String(),
              from: TxEndpoint(tabId: 'company', accountId: cmp.id),
              to: TxEndpoint(tabId: 'company_process', accountId: cmp.id),
              fromName: cmp.name,
              toName: 'Company Process (${cmp.name})',
              originalAmount: tot,
              myMoney: tot,
              deductedAmount: tot,
              receiverCredited: tot,
              amount: tot,
              note: noteCtrl.text.trim(),
              type: 'Company Process',
              details: {
                'Per kg': LedgerEngine.fmt(r),
                'kg': LedgerEngine.fmt(k),
                'Per kg × kg': LedgerEngine.fmt(sub),
                'Additional Amount': LedgerEngine.fmt(add),
                'Total Amount': LedgerEngine.fmt(tot),
              },
            );
            await state.addTransaction(tx);
            if (ctx.mounted) Navigator.pop(ctx);
            if (context.mounted)
              await showTranscriptDialog(context, tx, showSuccessBanner: true);
          },
          child: const Text('Confirm & Process'),
        ),
      ],
    ),
  );
}

Future<void> showWasteOffalsSheet(
    BuildContext context, LedgerAccount acc) async {
  final state = context.read<AppState>();
  final rateCtrl = TextEditingController();
  final countCtrl = TextEditingController();
  final kutCtrl = TextEditingController(text: '0');
  final noteCtrl = TextEditingController();

  await showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Offals — ${acc.name}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
              controller: rateCtrl,
              keyboardType: TextInputType.number,
              decoration:
                  const InputDecoration(labelText: 'Per Animal Rate *')),
          TextField(
              controller: countCtrl,
              keyboardType: TextInputType.number,
              decoration:
                  const InputDecoration(labelText: 'Number of Animals *')),
          TextField(
              controller: kutCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Kutothy')),
          TextField(
              controller: noteCtrl,
              decoration: const InputDecoration(labelText: 'Note')),
        ],
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(
          onPressed: () async {
            final r = double.tryParse(rateCtrl.text) ?? 0.0;
            final c = double.tryParse(countCtrl.text) ?? 0.0;
            final k = double.tryParse(kutCtrl.text) ?? 0.0;
            final tot = r * c;
            if (tot <= 0) return;
            final net = tot - k;
            final now = DateTime.now();
            final tx = LedgerTransaction(
              id: generateUid(),
              date: LedgerEngine.localDate(),
              time: DateFormat('h:mm:ss a').format(now),
              timestamp: now.toIso8601String(),
              from:
                  const TxEndpoint(tabId: 'external', accountId: 'offals_calc'),
              to: TxEndpoint(tabId: 'waste', accountId: acc.id),
              fromName: 'Offals Entry',
              toName: acc.name,
              originalAmount: net,
              myMoney: net,
              deductedAmount: 0,
              receiverCredited: net,
              amount: net,
              note: noteCtrl.text.trim(),
              type: 'Offals Entry',
              details: {
                'Per Animal Rate': LedgerEngine.fmt(r),
                'Number of Animals': LedgerEngine.fmt(c),
                'Total (Rate × Animals)': LedgerEngine.fmt(tot),
                'Kutothy': LedgerEngine.fmt(k),
                'Added (Total − Kutothy)': LedgerEngine.fmt(net),
              },
            );
            await state.addTransaction(tx);
            if (ctx.mounted) Navigator.pop(ctx);
            if (context.mounted)
              await showTranscriptDialog(context, tx, showSuccessBanner: true);
          },
          child: const Text('Add to Account'),
        ),
      ],
    ),
  );
}

Future<void> showCommissionCashSheet(
    BuildContext context, LedgerAccount commAcc) async {
  final state = context.read<AppState>();
  final cashAccs = state.accountsForTab('cash');
  String? targetId = cashAccs.firstOrNull?.id;
  final amtCtrl = TextEditingController();
  final noteCtrl = TextEditingController();

  await showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) => AlertDialog(
        title: Text('Cash Transfer — ${commAcc.name}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              value: targetId,
              decoration:
                  const InputDecoration(labelText: 'Select Name (Cash Tab) *'),
              items: cashAccs
                  .map(
                      (c) => DropdownMenuItem(value: c.id, child: Text(c.name)))
                  .toList(),
              onChanged: (v) => setS(() => targetId = v),
            ),
            TextField(
                controller: amtCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Amount *')),
            TextField(
                controller: noteCtrl,
                decoration: const InputDecoration(labelText: 'Note')),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () async {
              final amt = double.tryParse(amtCtrl.text) ?? 0.0;
              if (targetId == null || amt <= 0) return;
              final cashAcc = state.findAccount('cash', targetId!)!;
              final now = DateTime.now();
              final tx = LedgerTransaction(
                id: generateUid(),
                date: LedgerEngine.localDate(),
                time: DateFormat('h:mm:ss a').format(now),
                timestamp: now.toIso8601String(),
                from: TxEndpoint(tabId: 'commission', accountId: commAcc.id),
                to: TxEndpoint(tabId: 'cash', accountId: cashAcc.id),
                fromName: commAcc.name,
                toName: cashAcc.name,
                originalAmount: amt,
                myMoney: amt,
                deductedAmount: amt,
                receiverCredited: amt,
                amount: amt,
                note: noteCtrl.text.trim(),
                type: 'Commission Cash Transfer',
                details: {
                  'Cash Account': cashAcc.name,
                  'Amount': LedgerEngine.fmt(amt)
                },
              );
              await state.addTransaction(tx);
              if (ctx.mounted) Navigator.pop(ctx);
              if (context.mounted)
                await showTranscriptDialog(context, tx,
                    showSuccessBanner: true);
            },
            child: const Text('Send Cash'),
          ),
        ],
      ),
    ),
  );
}

Future<void> showCashAddSheet(BuildContext context, LedgerAccount acc) async {
  final state = context.read<AppState>();
  final amtCtrl = TextEditingController();
  final noteCtrl = TextEditingController();
  await showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Add — ${acc.name}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
              controller: amtCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Enter amount *')),
          TextField(
              controller: noteCtrl,
              decoration: const InputDecoration(labelText: 'Note')),
        ],
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(
          onPressed: () async {
            final amt = double.tryParse(amtCtrl.text) ?? 0.0;
            if (amt <= 0) return;
            final now = DateTime.now();
            final tx = LedgerTransaction(
              id: generateUid(),
              date: LedgerEngine.localDate(),
              time: DateFormat('h:mm:ss a').format(now),
              timestamp: now.toIso8601String(),
              from: const TxEndpoint(tabId: 'external', accountId: 'cash_add'),
              to: TxEndpoint(tabId: 'cash', accountId: acc.id),
              fromName: 'Cash Add',
              toName: acc.name,
              originalAmount: amt,
              myMoney: amt,
              deductedAmount: 0,
              receiverCredited: amt,
              amount: amt,
              note: noteCtrl.text.trim(),
              type: 'Cash Addition',
              details: {
                'Cash Account': acc.name,
                'Added Amount': LedgerEngine.fmt(amt)
              },
            );
            await state.addTransaction(tx);
            if (ctx.mounted) Navigator.pop(ctx);
            if (context.mounted)
              await showTranscriptDialog(context, tx, showSuccessBanner: true);
          },
          child: const Text('Add'),
        ),
      ],
    ),
  );
}

Future<void> showCashConsumedSheet(
    BuildContext context, LedgerAccount acc) async {
  final state = context.read<AppState>();
  final amtCtrl = TextEditingController();
  final noteCtrl = TextEditingController();
  await showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Consumed — ${acc.name}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
              controller: amtCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Amount *')),
          TextField(
              controller: noteCtrl,
              decoration: const InputDecoration(labelText: 'Note')),
        ],
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(
          onPressed: () async {
            final amt = double.tryParse(amtCtrl.text) ?? 0.0;
            if (amt <= 0) return;
            final now = DateTime.now();
            final tx = LedgerTransaction(
              id: generateUid(),
              date: LedgerEngine.localDate(),
              time: DateFormat('h:mm:ss a').format(now),
              timestamp: now.toIso8601String(),
              from: TxEndpoint(tabId: 'cash', accountId: acc.id),
              to: TxEndpoint(tabId: 'cash_consumed', accountId: acc.id),
              fromName: acc.name,
              toName: 'Consumed',
              originalAmount: amt,
              myMoney: amt,
              deductedAmount: amt,
              receiverCredited: amt,
              amount: amt,
              note: noteCtrl.text.trim(),
              type: 'Consumed',
              details: {
                'Status': 'Consumed',
                'Consumed Amount': LedgerEngine.fmt(amt)
              },
            );
            await state.addTransaction(tx);
            if (ctx.mounted) Navigator.pop(ctx);
            if (context.mounted)
              await showTranscriptDialog(context, tx, showSuccessBanner: true);
          },
          child: const Text('Consumed'),
        ),
      ],
    ),
  );
}

Future<void> showPartyAddSheet(
    BuildContext context, LedgerAccount party) async {
  final state = context.read<AppState>();
  final amtCtrl = TextEditingController();
  final givenCtrl = TextEditingController();
  final noteCtrl = TextEditingController();
  await showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Add — ${party.name}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
              controller: amtCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Amount *')),
          TextField(
              controller: givenCtrl,
              decoration: const InputDecoration(labelText: 'Given *')),
          TextField(
              controller: noteCtrl,
              decoration: const InputDecoration(labelText: 'Note')),
        ],
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(
          onPressed: () async {
            final amt = double.tryParse(amtCtrl.text) ?? 0.0;
            final given = givenCtrl.text.trim();
            if (amt <= 0 || given.isEmpty) return;
            final now = DateTime.now();
            final tx = LedgerTransaction(
              id: generateUid(),
              date: LedgerEngine.localDate(),
              time: DateFormat('h:mm:ss a').format(now),
              timestamp: now.toIso8601String(),
              from: const TxEndpoint(tabId: 'external', accountId: 'party_add'),
              to: TxEndpoint(tabId: 'parties', accountId: party.id),
              fromName: 'Direct Add',
              toName: party.name,
              originalAmount: amt,
              myMoney: amt,
              deductedAmount: 0,
              receiverCredited: amt,
              amount: amt,
              note: noteCtrl.text.trim(),
              type: 'Direct Addition',
              details: {'Amount': LedgerEngine.fmt(amt), 'Given': given},
            );
            await state.addTransaction(tx);
            if (ctx.mounted) Navigator.pop(ctx);
            if (context.mounted)
              await showTranscriptDialog(context, tx, showSuccessBanner: true);
          },
          child: const Text('Add to Account'),
        ),
      ],
    ),
  );
}

Future<void> showEditTransactionSheet(
    BuildContext context, LedgerTransaction tx) async {
  final state = context.read<AppState>();
  final amtCtrl =
      TextEditingController(text: '${LedgerEngine.txOriginalAmount(tx)}');
  final dateCtrl = TextEditingController(text: tx.date);
  final noteCtrl = TextEditingController(text: tx.note);

  await showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Edit Transaction #${tx.id}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
              controller: amtCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Amount *')),
          TextField(
              controller: dateCtrl,
              decoration: const InputDecoration(labelText: 'Date *')),
          TextField(
              controller: noteCtrl,
              decoration: const InputDecoration(labelText: 'Note')),
        ],
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(
          onPressed: () async {
            final amt = double.tryParse(amtCtrl.text) ?? 0.0;
            if (amt <= 0) return;
            tx.originalAmount = amt;
            tx.deductedAmount = amt;
            if (LedgerEngine.isCommissionTx(tx)) {
              tx.commissionAmount = amt * (tx.commissionPercent / 100.0);
              tx.myMoney =
                  (amt - tx.commissionAmount).clamp(0.0, double.infinity);
              tx.receiverCredited = tx.myMoney;
              tx.amount = tx.myMoney;
            } else {
              tx.receiverCredited = amt;
              tx.amount = amt;
            }
            tx.date = dateCtrl.text.trim();
            tx.note = noteCtrl.text.trim();
            await state.updateTransaction(tx);
            if (ctx.mounted) Navigator.pop(ctx);
          },
          child: const Text('Save Changes'),
        ),
      ],
    ),
  );
}
