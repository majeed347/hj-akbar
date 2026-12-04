import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../engine/ledger_engine.dart';
import '../state/app_state.dart';
import 'modals/history_ledger_screen.dart';
import 'modals/send_money_sheet.dart';

class OverviewScreen extends StatelessWidget {
  const OverviewScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final total = state.accounts.fold(
      0.0,
      (s, a) =>
          s +
          LedgerEngine.getEffectiveAccountBalance(
            a.tabId,
            a.id,
            state.accounts,
            state.transactions,
            includeExpenses: state.chartIncludeExpenses,
            includeCash: state.chartIncludeCash,
          ),
    );
    final neg = state.accounts
        .where((a) =>
            LedgerEngine.getEffectiveAccountBalance(
              a.tabId,
              a.id,
              state.accounts,
              state.transactions,
              includeExpenses: state.chartIncludeExpenses,
              includeCash: state.chartIncludeCash,
            ) <
            0)
        .length;

    final series = LedgerEngine.getChartSeries(
      scope: state.chartScope,
      accounts: state.accounts,
      transactions: state.transactions,
      includeExpenses: state.chartIncludeExpenses,
      includeCash: state.chartIncludeCash,
    );

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('DASHBOARD / OVERVIEW', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF3B82F6))),
                Text('HAJI ALI AKBAR enterprises', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              ],
            ),
            if (state.canEditTab('overview'))
              FilledButton.icon(
                onPressed: () => showSendMoneySheet(context),
                icon: const Icon(Icons.send, size: 16),
                label: const Text('Send Money'),
              ),
          ],
        ),
        const SizedBox(height: 14),
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          childAspectRatio: 2.1,
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          children: [
            _statCard('TOTAL ACCOUNTS', '${state.accounts.length}'),
            _statCard('TRANSACTIONS', '${state.transactions.length}'),
            _statCard('NEGATIVE ACCOUNTS', '$neg'),
            _statCard('NET SYSTEM BALANCE', LedgerEngine.fmt(total)),
          ],
        ),
        const SizedBox(height: 14),
        Card(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final entry in {
                      'all_accounts': 'All Accounts',
                      'by_tab': 'All Tabs',
                      'cash_tab': 'Cash Tab',
                      'positive': 'Positive',
                      'negative': 'Negative',
                    }.entries)
                      ChoiceChip(
                        label: Text(entry.value, style: const TextStyle(fontSize: 11.5)),
                        selected: state.chartScope == entry.key,
                        onSelected: (_) {
                          state.chartScope = entry.key;
                          state.notifyListeners();
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    FilterChip(
                      label: Text('Expenses: ${state.chartIncludeExpenses ? "ON" : "OFF"}', style: const TextStyle(fontSize: 11.5)),
                      selected: state.chartIncludeExpenses,
                      onSelected: (v) {
                        state.chartIncludeExpenses = v;
                        state.notifyListeners();
                      },
                    ),
                    FilterChip(
                      label: Text('Cash: ${state.chartIncludeCash ? "ON" : "OFF"}', style: const TextStyle(fontSize: 11.5)),
                      selected: state.chartIncludeCash,
                      onSelected: (v) {
                        state.chartIncludeCash = v;
                        state.notifyListeners();
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        _donutCard(context, series),
        const SizedBox(height: 12),
        _barsCard(context, series),
        const SizedBox(height: 14),
        InkWell(
          onTap: () => openHistoryLedgerScreen(context),
          borderRadius: BorderRadius.circular(16),
          child: Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(color: const Color(0xFFEFF6FF), borderRadius: BorderRadius.circular(10)),
                    child: const Icon(Icons.table_chart, color: Color(0xFF2563EB)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Master Transaction History & Transcripts', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
                        Text('${state.transactions.length} records · Tap to open full table & PDF transcripts', style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B))),
                      ],
                    ),
                  ),
                  const Icon(Icons.arrow_forward_ios, size: 16),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _statCard(String label, String val) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(label, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Color(0xFF64748B))),
            const SizedBox(height: 4),
            Text(val, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          ],
        ),
      ),
    );
  }

  Widget _donutCard(BuildContext context, ChartSeries series) {
    final activeItems = series.items.where((x) => x.mag > 0).toList();
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(series.title, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
            Text(series.subtitle, style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B))),
            const SizedBox(height: 14),
            Row(
              children: [
                SizedBox(
                  width: 140,
                  height: 140,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CustomPaint(size: const Size(140, 140), painter: _DonutPainter(activeItems)),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('NET', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: Color(0xFF64748B))),
                          Text(
                            LedgerEngine.fmt(series.netBal),
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: series.netBal < 0 ? const Color(0xFFDC2626) : const Color(0xFF059669),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: activeItems.isEmpty
                      ? const Text('No non-zero balances to chart.', style: TextStyle(fontSize: 12, color: Color(0xFF64748B)))
                      : Column(
                          children: activeItems.take(6).map((it) {
                            return InkWell(
                              onTap: () => openHistoryLedgerScreen(context, tabId: it.tabId, accountId: it.id == it.tabId ? null : it.id),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 4),
                                child: Row(
                                  children: [
                                    Container(width: 10, height: 10, decoration: BoxDecoration(color: Color(it.colorHex), borderRadius: BorderRadius.circular(3))),
                                    const SizedBox(width: 6),
                                    Expanded(child: Text(it.name, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700))),
                                    Text(
                                      '${it.balance < 0 ? "-" : "+"}${LedgerEngine.fmt(it.mag)}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                        color: it.balance < 0 ? const Color(0xFFDC2626) : const Color(0xFF059669),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _barsCard(BuildContext context, ChartSeries series) {
    final activeItems = series.items.where((x) => x.mag > 0).toList();
    final maxMag = activeItems.isEmpty ? 1.0 : activeItems.map((e) => e.mag).reduce(max);
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Account Balance Comparison', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            if (activeItems.isEmpty)
              const Text('No account balances available.', style: TextStyle(fontSize: 12, color: Color(0xFF64748B)))
            else
              ...activeItems.map((it) {
                final frac = (it.mag / maxMag).clamp(0.04, 1.0);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(child: Text(it.name, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5))),
                          Text(
                            '${it.balance < 0 ? "-" : "+"}${LedgerEngine.fmt(it.mag)}',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: it.balance < 0 ? const Color(0xFFDC2626) : const Color(0xFF059669),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      LinearProgressIndicator(
                        value: frac,
                        minHeight: 7,
                        borderRadius: BorderRadius.circular(999),
                        backgroundColor: const Color(0xFFE2E8F0),
                        valueColor: AlwaysStoppedAnimation(Color(it.colorHex)),
                      ),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  final List<ChartItem> items;
  _DonutPainter(this.items);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = min(size.width, size.height) / 2 - 8;
    const stroke = 22.0;
    final total = items.fold(0.0, (s, e) => s + e.mag);
    if (items.isEmpty || total <= 0) {
      canvas.drawCircle(center, radius, Paint()..color = const Color(0xFFE2E8F0)..style = PaintingStyle.stroke..strokeWidth = stroke);
      return;
    }
    double start = -pi / 2;
    for (final it in items) {
      final sweep = (it.mag / total) * 2 * pi;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        start,
        sweep,
        false,
        Paint()..color = Color(it.colorHex)..style = PaintingStyle.stroke..strokeWidth = stroke,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) => oldDelegate.items != items;
}
