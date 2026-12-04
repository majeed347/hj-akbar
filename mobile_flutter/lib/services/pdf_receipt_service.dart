import 'dart:convert';
import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../engine/ledger_engine.dart';
import '../models/ledger_models.dart';

class PdfReceiptService {
  static Uint8List? _decodeLogoBytes(String logoBase64) {
    if (logoBase64.isEmpty) return null;
    try {
      final raw =
          logoBase64.contains(',') ? logoBase64.split(',').last : logoBase64;
      return base64Decode(raw);
    } catch (_) {
      return null;
    }
  }

  static Future<void> printOrShareTranscripts({
    required List<LedgerTransaction> transactions,
    required BrandConfig brand,
    required String docTitle,
  }) async {
    if (transactions.isEmpty) return;

    final doc = pw.Document();
    final logoBytes = _decodeLogoBytes(brand.logoBase64);
    final pw.MemoryImage? logoImg =
        logoBytes != null ? pw.MemoryImage(logoBytes) : null;

    for (int i = 0; i < transactions.length; i++) {
      final tx = transactions[i];
      final isCut = LedgerEngine.isDeductionOnlyTx(tx);
      final hideSender = LedgerEngine.isHideSenderTransfer(tx);
      final sentAmt = LedgerEngine.txSentAmount(tx);
      final isComm = LedgerEngine.isCommissionTx(tx);

      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(32),
          build: (context) {
            return pw.Stack(
              children: [
                if (logoImg != null)
                  pw.Positioned.fill(
                    child: pw.Center(
                      child: pw.Opacity(
                        opacity: 0.08,
                        child: pw.Transform.rotate(
                          angle: -0.28,
                          child: pw.Image(logoImg,
                              width: 220, height: 220, fit: pw.BoxFit.contain),
                        ),
                      ),
                    ),
                  ),
                pw.Container(
                  decoration: pw.BoxDecoration(
                    border:
                        pw.Border.all(color: PdfColors.blueGrey700, width: 1.5),
                    borderRadius: pw.BorderRadius.circular(10),
                  ),
                  padding: const pw.EdgeInsets.all(18),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                    children: [
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.center,
                        children: [
                          if (logoImg != null) ...[
                            pw.Image(logoImg,
                                width: 32, height: 32, fit: pw.BoxFit.contain),
                            pw.SizedBox(width: 8),
                          ],
                          pw.Text(
                            'HAJI ALI AKBAR enterprises',
                            style: pw.TextStyle(
                                fontSize: 15,
                                fontWeight: pw.FontWeight.bold,
                                color: PdfColors.blueGrey900),
                          ),
                        ],
                      ),
                      pw.SizedBox(height: 6),
                      pw.Center(
                        child: pw.Text(
                          docTitle.toUpperCase(),
                          style: pw.TextStyle(
                              fontSize: 12,
                              fontWeight: pw.FontWeight.bold,
                              color: PdfColors.blue800),
                        ),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Center(
                        child: pw.Text(
                          'Receipt #${tx.id}  |  ${tx.date} at ${tx.time}  |  ${i + 1} of ${transactions.length}',
                          style: const pw.TextStyle(
                              fontSize: 9.5, color: PdfColors.grey700),
                        ),
                      ),
                      pw.Divider(
                          thickness: 1, borderStyle: pw.BorderStyle.dashed),
                      pw.SizedBox(height: 8),
                      pw.Row(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Expanded(
                            child: pw.Container(
                              padding: const pw.EdgeInsets.all(10),
                              decoration: pw.BoxDecoration(
                                color: PdfColors.grey100,
                                borderRadius: pw.BorderRadius.circular(6),
                                border: pw.Border.all(color: PdfColors.grey300),
                              ),
                              child: pw.Column(
                                crossAxisAlignment: pw.CrossAxisAlignment.start,
                                children: [
                                  pw.Text(
                                    isCut
                                        ? 'ACCOUNT DEDUCTED'
                                        : (hideSender
                                            ? 'FROM (SENDER)'
                                            : 'FROM / SENDER'),
                                    style: pw.TextStyle(
                                        fontSize: 8.5,
                                        fontWeight: pw.FontWeight.bold,
                                        color: PdfColors.grey700),
                                  ),
                                  pw.SizedBox(height: 3),
                                  pw.Text(tx.fromName,
                                      style: pw.TextStyle(
                                          fontSize: 11,
                                          fontWeight: pw.FontWeight.bold)),
                                  pw.Text(tabDisplayName(tx.from.tabId),
                                      style: const pw.TextStyle(
                                          fontSize: 9.5,
                                          color: PdfColors.grey700)),
                                ],
                              ),
                            ),
                          ),
                          pw.SizedBox(width: 10),
                          pw.Expanded(
                            child: pw.Container(
                              padding: const pw.EdgeInsets.all(10),
                              decoration: pw.BoxDecoration(
                                color: PdfColors.grey100,
                                borderRadius: pw.BorderRadius.circular(6),
                                border: pw.Border.all(color: PdfColors.grey300),
                              ),
                              child: pw.Column(
                                crossAxisAlignment: pw.CrossAxisAlignment.start,
                                children: [
                                  pw.Text(
                                    isCut
                                        ? 'TARGET / ENTRY'
                                        : 'RECEIVER ACCOUNT',
                                    style: pw.TextStyle(
                                        fontSize: 8.5,
                                        fontWeight: pw.FontWeight.bold,
                                        color: PdfColors.grey700),
                                  ),
                                  pw.SizedBox(height: 3),
                                  pw.Text(tx.toName,
                                      style: pw.TextStyle(
                                          fontSize: 11,
                                          fontWeight: pw.FontWeight.bold)),
                                  pw.Text(tabDisplayName(tx.to.tabId),
                                      style: const pw.TextStyle(
                                          fontSize: 9.5,
                                          color: PdfColors.grey700)),
                                  if (!isCut) ...[
                                    pw.SizedBox(height: 4),
                                    pw.Text(
                                      'Before: ${LedgerEngine.fmt(tx.receiverBefore)} -> After: ${LedgerEngine.fmt(tx.receiverAfter)}',
                                      style: pw.TextStyle(
                                          fontSize: 9,
                                          fontWeight: pw.FontWeight.bold,
                                          color: PdfColors.green800),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      pw.SizedBox(height: 12),
                      pw.Divider(
                          thickness: 1, borderStyle: pw.BorderStyle.dashed),
                      _kvRow('Transaction Type', tx.type),
                      if (!isCut) ...[
                        _kvRow('Receiver Balance Before',
                            LedgerEngine.fmt(tx.receiverBefore)),
                        _kvRow('Receiver Balance After',
                            LedgerEngine.fmt(tx.receiverAfter)),
                      ],
                      ...tx.details.entries
                          .map((e) => _kvRow(e.key, e.value.toString())),
                      if (isComm) ...[
                        _kvRow('Amount Sent', LedgerEngine.fmt(sentAmt)),
                        _kvRow(
                            'Commission % (${LedgerEngine.fmt(tx.commissionPercent)}%)',
                            LedgerEngine.fmt(
                                LedgerEngine.txCommissionMoney(tx))),
                        _kvRow('Net Credited to Receiver',
                            '+ ${LedgerEngine.fmt(LedgerEngine.txMyMoney(tx))}'),
                      ] else ...[
                        _kvRow(
                            isCut ? 'Total Deducted' : 'Amount Sent',
                            isCut
                                ? '- ${LedgerEngine.fmt(LedgerEngine.txOriginalAmount(tx))}'
                                : LedgerEngine.fmt(sentAmt)),
                      ],
                      if (tx.note.isNotEmpty) _kvRow('Note / Remarks', tx.note),
                      pw.Divider(
                          thickness: 1, borderStyle: pw.BorderStyle.dashed),
                      pw.SizedBox(height: 6),
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Text(
                            isCut ? 'Total Amount Deducted' : 'Amount Sent',
                            style: pw.TextStyle(
                              fontSize: 13,
                              fontWeight: pw.FontWeight.bold,
                              color:
                                  isCut ? PdfColors.red700 : PdfColors.green800,
                            ),
                          ),
                          pw.Text(
                            isCut
                                ? '- ${LedgerEngine.fmt(LedgerEngine.txReceiverCredit(tx))}'
                                : LedgerEngine.fmt(sentAmt),
                            style: pw.TextStyle(
                              fontSize: 14,
                              fontWeight: pw.FontWeight.bold,
                              color:
                                  isCut ? PdfColors.red700 : PdfColors.green800,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      );
    }

    await Printing.layoutPdf(
      name: docTitle,
      onLayout: (format) async => doc.save(),
    );
  }

  static pw.Widget _kvRow(String k, String v) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 3),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(k,
              style:
                  const pw.TextStyle(fontSize: 10, color: PdfColors.grey800)),
          pw.Text(v,
              style:
                  pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
        ],
      ),
    );
  }
}
