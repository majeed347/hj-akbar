import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../engine/ledger_engine.dart';
import '../../models/ledger_models.dart';
import '../../services/pdf_receipt_service.dart';
import '../../state/app_state.dart';

Future<void> showTranscriptDialog(
  BuildContext context,
  LedgerTransaction tx, {
  bool showSuccessBanner = false,
}) async {
  final state = context.read<AppState>();
  final isCut = LedgerEngine.isDeductionOnlyTx(tx);
  final hideSender = LedgerEngine.isHideSenderTransfer(tx);
  final sentAmt = LedgerEngine.txSentAmount(tx);
  final isComm = LedgerEngine.isCommissionTx(tx);

  await showDialog(
    context: context,
    builder: (ctx) => Dialog(
      insetPadding: const EdgeInsets.all(14),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (showSuccessBanner)
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color:
                      isCut ? const Color(0xFFDC2626) : const Color(0xFF059669),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  isCut
                      ? 'Deduction Saved & Balance Updated!'
                      : 'Money Sent Successfully!',
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w800),
                ),
              ),
            const Center(
              child: Text('HAJI ALI AKBAR enterprises',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
            ),
            Center(
              child: Text('Receipt #${tx.id} · ${tx.date} at ${tx.time}',
                  style: const TextStyle(
                      fontSize: 11.5, color: Color(0xFF64748B))),
            ),
            const Divider(height: 20),
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFE2E8F0))),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(isCut ? 'ACCOUNT DEDUCTED' : 'FROM (SENDER)',
                            style: const TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF64748B))),
                        Text(tx.fromName,
                            style:
                                const TextStyle(fontWeight: FontWeight.w800)),
                        Text(tabDisplayName(tx.from.tabId),
                            style: const TextStyle(
                                fontSize: 11, color: Color(0xFF64748B))),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFE2E8F0))),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(isCut ? 'TARGET / ENTRY' : 'RECEIVER ACCOUNT',
                            style: const TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF64748B))),
                        Text(tx.toName,
                            style:
                                const TextStyle(fontWeight: FontWeight.w800)),
                        Text(tabDisplayName(tx.to.tabId),
                            style: const TextStyle(
                                fontSize: 11, color: Color(0xFF64748B))),
                        if (!isCut)
                          Text(
                            'Before: ${LedgerEngine.fmt(tx.receiverBefore)} -> After: ${LedgerEngine.fmt(tx.receiverAfter)}',
                            style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF059669)),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const Divider(height: 20),
            _row('Transaction Type', tx.type),
            if (!isCut) ...[
              _row('Receiver Balance Before',
                  LedgerEngine.fmt(tx.receiverBefore)),
              _row(
                  'Receiver Balance After', LedgerEngine.fmt(tx.receiverAfter)),
            ],
            ...tx.details.entries.map((e) => _row(e.key, e.value.toString())),
            if (isComm) ...[
              _row('Amount Sent', LedgerEngine.fmt(sentAmt)),
              _row('Commission % (${LedgerEngine.fmt(tx.commissionPercent)}%)',
                  LedgerEngine.fmt(LedgerEngine.txCommissionMoney(tx))),
              _row('Net Credited to Receiver',
                  '+ ${LedgerEngine.fmt(LedgerEngine.txMyMoney(tx))}'),
            ] else if (!hideSender) ...[
              _row('Amount', LedgerEngine.fmt(sentAmt)),
            ] else
              _row('Amount Sent', LedgerEngine.fmt(sentAmt)),
            if (tx.note.isNotEmpty) _row('Note', tx.note),
            const Divider(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(isCut ? 'Total Deducted' : 'Amount Sent',
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 15)),
                Text(
                  isCut
                      ? '- ${LedgerEngine.fmt(LedgerEngine.txReceiverCredit(tx))}'
                      : LedgerEngine.fmt(sentAmt),
                  style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      color: isCut
                          ? const Color(0xFFDC2626)
                          : const Color(0xFF059669)),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                OutlinedButton.icon(
                  onPressed: () => PdfReceiptService.printOrShareTranscripts(
                    transactions: [tx],
                    brand: state.brand,
                    docTitle: 'Official Transaction Transcript',
                  ),
                  icon: const Icon(Icons.picture_as_pdf, size: 16),
                  label: const Text('Save / Print PDF'),
                ),
                const SizedBox(width: 8),
                FilledButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Done')),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

Widget _row(String k, String v) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(k,
              style: const TextStyle(fontSize: 12, color: Color(0xFF475569))),
          Flexible(
              child: Text(v,
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                      fontSize: 12.5, fontWeight: FontWeight.w700))),
        ],
      ),
    );
