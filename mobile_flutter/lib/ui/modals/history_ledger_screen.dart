import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../engine/ledger_engine.dart';
import '../../models/ledger_models.dart';
import '../../services/pdf_receipt_service.dart';
import '../../state/app_state.dart';
import 'special_action_sheets.dart';
import 'transcript_receipt_dialog.dart';

void openHistoryLedgerScreen(BuildContext context,
    {String? tabId, String? accountId}) {
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => HistoryLedgerScreen(tabId: tabId, accountId: accountId),
    ),
  );
}

class HistoryLedgerScreen extends StatefulWidget {
  final String? tabId;
  final String? accountId;

  const HistoryLedgerScreen({super.key, this.tabId, this.accountId});

  @override
  State<HistoryLedgerScreen> createState() => _HistoryLedgerScreenState();
}

class _HistoryLedgerScreenState extends State<HistoryLedgerScreen> {
  String _query = '';
  String _dateFilter = '';

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final tId = widget.tabId;
    final aId = widget.accountId;
    final accObj =
        (tId != null && aId != null) ? state.findAccount(tId, aId) : null;
    final isCommView = tId == 'commission';

    final txs = state.transactions
        .where((tx) {
          if (tId != null) {
            final mFrom = tx.from.tabId == tId &&
                (aId == null || tx.from.accountId == aId);
            final mTo =
                tx.to.tabId == tId && (aId == null || tx.to.accountId == aId);
            if (!mFrom && !mTo) return false;
          }
          if (_dateFilter.isNotEmpty && tx.date != _dateFilter) return false;
          if (_query.isNotEmpty) {
            final q = _query.toLowerCase();
            final hay =
                '${tx.id} ${tx.fromName} ${tx.toName} ${tx.note} ${tx.type} ${tx.details}'
                    .toLowerCase();
            if (!hay.contains(q)) return false;
          }
          return true;
        })
        .toList()
        .reversed
        .toList();

    double totalIn = 0;
    double totalOut = 0;
    double sumOrig = 0;
    double sumMy = 0;
    double sumComm = 0;

    for (final tx in txs) {
      final isIncoming = accObj != null
          ? (tx.to.tabId == tId && tx.to.accountId == aId)
          : (tId != null
              ? tx.to.tabId == tId
              : !LedgerEngine.isDeductionOnlyTx(tx));
      final isOutgoing = accObj != null
          ? (tx.from.tabId == tId && tx.from.accountId == aId)
          : (tId != null
              ? tx.from.tabId == tId
              : LedgerEngine.isDeductionOnlyTx(tx));
      if (isIncoming) totalIn += LedgerEngine.txReceiverCredit(tx);
      if (isOutgoing) totalOut += LedgerEngine.txSenderCut(tx);
      if (isCommView) {
        sumOrig += LedgerEngine.txOriginalAmount(tx);
        sumMy += LedgerEngine.txMyMoney(tx);
        sumComm += LedgerEngine.txCommissionMoney(tx);
      }
    }

    final title = accObj != null
        ? '${accObj.name} (${tabDisplayName(tId)})'
        : (tId != null ? '${tabDisplayName(tId)} History' : 'Master History');

    return Scaffold(
      appBar: AppBar(
        title: Text(title,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        actions: [
          IconButton(
            tooltip: 'Download / Print PDF',
            icon: const Icon(Icons.picture_as_pdf),
            onPressed: () => PdfReceiptService.printOrShareTranscripts(
              transactions: txs,
              brand: state.brand,
              docTitle: title,
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    decoration: const InputDecoration(
                      hintText: 'Search account, vehicle, receipt #, note...',
                      isDense: true,
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.search),
                    ),
                    onChanged: (v) => setState(() => _query = v),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: DateTime.now(),
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2035),
                    );
                    if (picked != null) {
                      setState(
                          () => _dateFilter = LedgerEngine.formatYMD(picked));
                    }
                  },
                  icon: const Icon(Icons.date_range, size: 16),
                  label: Text(_dateFilter.isEmpty ? 'Date' : _dateFilter,
                      style: const TextStyle(fontSize: 12)),
                ),
                if (_dateFilter.isNotEmpty || _query.isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () => setState(() {
                      _query = '';
                      _dateFilter = '';
                    }),
                  ),
              ],
            ),
          ),
          Expanded(
            child: txs.isEmpty
                ? const Center(child: Text('No transactions found.'))
                : ListView.separated(
                    itemCount: txs.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (ctx, idx) {
                      final tx = txs[idx];
                      final isCut = LedgerEngine.isDeductionOnlyTx(tx);
                      final isSalDue = LedgerEngine.isSalaryDueTx(tx);
                      final isIncoming = accObj != null
                          ? (tx.to.tabId == tId && tx.to.accountId == aId)
                          : (tId != null ? tx.to.tabId == tId : !isCut);
                      final rowAmt = (isCut || isSalDue)
                          ? LedgerEngine.txSenderCut(tx)
                          : LedgerEngine.txSentAmount(tx);
                      final canEditThis = state.canEditTab(
                          tx.from.tabId == 'external'
                              ? tx.to.tabId
                              : tx.from.tabId);

                      return ListTile(
                        onTap: () => showTranscriptDialog(context, tx),
                        title: Text('${tx.fromName} -> ${tx.toName}',
                            style: const TextStyle(
                                fontWeight: FontWeight.w700, fontSize: 13.5)),
                        subtitle: Text(
                            '${tx.date} · #${tx.id} · ${tx.type}${tx.note.isNotEmpty ? " · ${tx.note}" : ""}',
                            style: const TextStyle(fontSize: 11.5)),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  '${(isCut || isSalDue || !isIncoming) ? "- " : "+ "}${LedgerEngine.fmt(rowAmt)}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: (isCut || isSalDue || !isIncoming)
                                        ? const Color(0xFFE11D48)
                                        : const Color(0xFF10B981),
                                  ),
                                ),
                                if (isIncoming && !isCut && !isSalDue)
                                  Text(
                                    'Bal: ${LedgerEngine.fmt(tx.receiverAfter)}',
                                    style: const TextStyle(
                                        fontSize: 10.5,
                                        color: Color(0xFF64748B)),
                                  ),
                              ],
                            ),
                            if (canEditThis)
                              PopupMenuButton<String>(
                                onSelected: (val) async {
                                  if (val == 'edit') {
                                    await showEditTransactionSheet(context, tx);
                                  } else if (val == 'del') {
                                    await state.deleteTransaction(tx);
                                  }
                                },
                                itemBuilder: (_) => const [
                                  PopupMenuItem(
                                      value: 'edit', child: Text('Edit')),
                                  PopupMenuItem(
                                      value: 'del',
                                      child: Text('Delete',
                                          style: TextStyle(
                                              color: Color(0xFFE11D48)))),
                                ],
                              ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
          Container(
            padding: const EdgeInsets.all(12),
            color: const Color(0xFFF8FAFC),
            child: SafeArea(
              top: false,
              child: Wrap(
                spacing: 14,
                runSpacing: 6,
                children: [
                  Text('Records: ${txs.length}',
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 12)),
                  if (isCommView) ...[
                    Text('Orig: ${LedgerEngine.fmt(sumOrig)}',
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 12)),
                    Text('My Amt: +${LedgerEngine.fmt(sumMy)}',
                        style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                            color: Color(0xFF059669))),
                    Text('Comm: ${LedgerEngine.fmt(sumComm)}',
                        style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                            color: Color(0xFFD97706))),
                  ] else ...[
                    Text('In: +${LedgerEngine.fmt(totalIn)}',
                        style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                            color: Color(0xFF059669))),
                    Text('Out: -${LedgerEngine.fmt(totalOut)}',
                        style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                            color: Color(0xFFE11D48))),
                    if (accObj != null)
                      Text(
                          'Closing Bal: ${LedgerEngine.fmt(state.balanceOf(tId!, aId!))}',
                          style: const TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 12)),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
