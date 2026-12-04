import 'dart:math';
import 'package:intl/intl.dart';
import '../models/ledger_models.dart';

class EmployeeSummary {
  final double netBal;
  final double monthlySalary;
  final double totalPaid;
  final double totalSalaryDueAccrued;
  final double advanceSaved;
  final double salaryOwed;

  const EmployeeSummary({
    required this.netBal,
    required this.monthlySalary,
    required this.totalPaid,
    required this.totalSalaryDueAccrued,
    required this.advanceSaved,
    required this.salaryOwed,
  });
}

class ChartItem {
  final String id;
  final String tabId;
  final String name;
  final String sub;
  final double balance;
  final double mag;
  final int colorHex;

  const ChartItem({
    required this.id,
    required this.tabId,
    required this.name,
    required this.sub,
    required this.balance,
    required this.mag,
    required this.colorHex,
  });
}

class ChartSeries {
  final String title;
  final String subtitle;
  final double totalMag;
  final double netBal;
  final List<ChartItem> items;

  const ChartSeries({
    required this.title,
    required this.subtitle,
    required this.totalMag,
    required this.netBal,
    required this.items,
  });
}

class LedgerEngine {
  static String fmt(num v) {
    final d = v.toDouble();
    final f = NumberFormat('#,##0.##');
    return f.format(d);
  }

  static String localDate() => DateFormat('yyyy-MM-dd').format(DateTime.now());

  static DateTime parseYMD(String ymd) {
    final parts = ymd.split('-');
    if (parts.length != 3) return DateTime.now();
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return DateTime.now();
    return DateTime(y, m, d, 12);
  }

  static String formatYMD(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

  static String addCycleDuration(String ymd, {String unit = 'month', int count = 1, int? payDay}) {
    final dt = parseYMD(ymd);
    final c = max(1, count);
    if (unit == 'days') {
      return formatYMD(dt.add(Duration(days: c)));
    }
    final targetDay = payDay != null ? min(31, max(1, payDay)) : dt.day;
    final firstOfTargetMonth = DateTime(dt.year, dt.month + c, 1, 12);
    final daysInMonth = DateTime(firstOfTargetMonth.year, firstOfTargetMonth.month + 1, 0).day;
    return formatYMD(DateTime(firstOfTargetMonth.year, firstOfTargetMonth.month, min(targetDay, daysInMonth), 12));
  }

  static bool isCommissionTx(LedgerTransaction tx) =>
      tx.to.tabId == 'commission' ||
      tx.type == 'Commission Transfer' ||
      tx.commissionAmount > 0 ||
      tx.commissionPercent > 0;

  static bool isMeatTx(LedgerTransaction tx) =>
      tx.type == 'Meat Purchase' || tx.to.tabId == 'meat_supply';

  static bool isVehicleTx(LedgerTransaction tx) =>
      tx.type == 'Vehicle Dispatch' || tx.to.tabId == 'vehicle_dispatch';

  static bool isCompanyProcessTx(LedgerTransaction tx) =>
      tx.type == 'Company Process' || tx.to.tabId == 'company_process';

  static bool isCashConsumedTx(LedgerTransaction tx) =>
      tx.type == 'Consumed' || tx.to.tabId == 'cash_consumed';

  static bool isDeductionOnlyTx(LedgerTransaction tx) =>
      isMeatTx(tx) || isVehicleTx(tx) || isCompanyProcessTx(tx) || isCashConsumedTx(tx);

  static bool isSalaryDueTx(LedgerTransaction tx) =>
      tx.type == 'Salary Due' || tx.to.tabId == 'salary_accrual';

  static bool isHideSenderTransfer(LedgerTransaction tx) =>
      !isDeductionOnlyTx(tx) && tx.from.tabId != 'external';

  static double txOriginalAmount(LedgerTransaction tx) =>
      tx.originalAmount != 0 ? tx.originalAmount : (tx.deductedAmount != 0 ? tx.deductedAmount : tx.amount);

  static double txCommissionMoney(LedgerTransaction tx) {
    if (!isCommissionTx(tx)) return 0;
    if (tx.commissionAmount > 0) return tx.commissionAmount;
    return txOriginalAmount(tx) * (tx.commissionPercent / 100.0);
  }

  static double txMyMoney(LedgerTransaction tx) {
    if (!isCommissionTx(tx)) return tx.amount;
    if (tx.myMoney > 0 || tx.commissionAmount > 0) return tx.myMoney;
    return max(0, txOriginalAmount(tx) - txCommissionMoney(tx));
  }

  static double txSenderCut(LedgerTransaction tx) => txOriginalAmount(tx);

  static double txReceiverCredit(LedgerTransaction tx) {
    if (isCommissionTx(tx)) return txMyMoney(tx);
    return tx.receiverCredited;
  }

  static double txSentAmount(LedgerTransaction tx) {
    if (isCommissionTx(tx)) return txOriginalAmount(tx);
    return tx.amount != 0 ? tx.amount : (tx.receiverCredited != 0 ? tx.receiverCredited : txOriginalAmount(tx));
  }

  static void recalculateAllBalancesAndSnapshots(
    List<LedgerAccount> accounts,
    List<LedgerTransaction> transactions,
  ) {
    final running = <String, double>{};
    for (final a in accounts) {
      running['${a.tabId}:${a.id}'] = a.opening;
    }

    for (final tx in transactions) {
      final sKey = '${tx.from.tabId}:${tx.from.accountId}';
      final rKey = '${tx.to.tabId}:${tx.to.accountId}';

      if (isSalaryDueTx(tx)) {
        final sBefore = running[sKey] ?? 0.0;
        final sAfter = sBefore - txSenderCut(tx);
        tx.senderBefore = sBefore;
        tx.senderAfter = sAfter;
        running[sKey] = sAfter;
        tx.receiverBefore = sBefore;
        tx.receiverAfter = sAfter;
        continue;
      }

      if (tx.from.tabId != 'external' && !isDeductionOnlyTx(tx)) {
        final sBefore = running[sKey] ?? 0.0;
        final sAfter = sBefore - txSenderCut(tx);
        tx.senderBefore = sBefore;
        tx.senderAfter = sAfter;
        running[sKey] = sAfter;
      } else {
        tx.senderBefore = 0.0;
        tx.senderAfter = 0.0;
      }

      if (tx.to.tabId != 'external' && !isDeductionOnlyTx(tx)) {
        final rBefore = running[rKey] ?? 0.0;
        final rAfter = rBefore + txReceiverCredit(tx);
        tx.receiverBefore = rBefore;
        tx.receiverAfter = rAfter;
        running[rKey] = rAfter;
      } else {
        tx.receiverBefore = 0.0;
        tx.receiverAfter = 0.0;
      }
    }
  }

  static double balance(
    String tabId,
    String accountId,
    List<LedgerAccount> accounts,
    List<LedgerTransaction> transactions,
  ) {
    LedgerAccount? acc;
    for (final a in accounts) {
      if (a.tabId == tabId && a.id == accountId) {
        acc = a;
        break;
      }
    }
    if (acc == null) return 0.0;
    double b = acc.opening;
    for (final tx in transactions) {
      if (tx.to.tabId == tabId && tx.to.accountId == accountId) {
        b += txReceiverCredit(tx);
      }
      if (tx.from.tabId == tabId && tx.from.accountId == accountId) {
        b -= txSenderCut(tx);
      }
    }
    return b;
  }

  static double getEffectiveAccountBalance(
    String tabId,
    String accountId,
    List<LedgerAccount> accounts,
    List<LedgerTransaction> transactions, {
    bool includeExpenses = false,
    bool includeCash = true,
  }) {
    final raw = balance(tabId, accountId, accounts, transactions);
    if (tabId == 'expenses') {
      return includeExpenses ? -raw.abs() : 0.0;
    }
    if (tabId == 'cash') {
      return includeCash ? raw : 0.0;
    }
    return raw;
  }

  static EmployeeSummary getEmployeeSummary(
    LedgerAccount emp,
    List<LedgerAccount> accounts,
    List<LedgerTransaction> transactions,
  ) {
    final netBal = balance('employees', emp.id, accounts, transactions);
    final monthlySalary = max(0.0, emp.monthlySalary);
    double totalPaid = 0;
    double totalDue = 0;
    for (final tx in transactions) {
      if (tx.to.tabId == 'employees' && tx.to.accountId == emp.id) {
        totalPaid += txReceiverCredit(tx);
      }
      if (tx.from.tabId == 'employees' && tx.from.accountId == emp.id && tx.type == 'Salary Due') {
        totalDue += txSenderCut(tx);
      }
    }
    return EmployeeSummary(
      netBal: netBal,
      monthlySalary: monthlySalary,
      totalPaid: totalPaid,
      totalSalaryDueAccrued: totalDue,
      advanceSaved: netBal > 0 ? netBal : 0.0,
      salaryOwed: netBal < 0 ? netBal.abs() : 0.0,
    );
  }

  static List<LedgerTransaction> processAllEmployeeSalaryCycles({
    required List<LedgerAccount> accounts,
    required List<LedgerTransaction> transactions,
    required String refDate,
  }) {
    final newlyCreated = <LedgerTransaction>[];
    final emps = accounts.where((a) => a.tabId == 'employees').toList();
    if (emps.isEmpty) return newlyCreated;

    for (final emp in emps) {
      if (!emp.active) continue;
      final monthlySal = max(0.0, emp.monthlySalary);
      final unit = emp.durationUnit.isEmpty ? 'month' : emp.durationUnit;
      final durVal = max(1, emp.durationValue);
      if (emp.startDate.isEmpty) emp.startDate = refDate;
      if (emp.nextDueDate.isEmpty) {
        emp.nextDueDate = addCycleDuration(emp.startDate, unit: unit, count: durVal, payDay: emp.payDay);
      }

      int guard = 0;
      while (emp.nextDueDate.isNotEmpty && refDate.compareTo(emp.nextDueDate) >= 0 && guard < 120) {
        guard++;
        final dueDate = emp.nextDueDate;
        final cycleIndex = emp.cyclesCompleted + 1;
        final cycleLabel = '$dueDate (Cycle #$cycleIndex)';

        if (monthlySal > 0) {
          final now = DateTime.now();
          final tx = LedgerTransaction(
            id: generateUid(),
            date: dueDate,
            time: DateFormat('h:mm:ss a').format(now),
            timestamp: now.toIso8601String(),
            seqOrder: transactions.length + 1,
            from: const TxEndpoint(tabId: 'employees', accountId: ''),
            to: const TxEndpoint(tabId: 'salary_accrual', accountId: ''),
            fromName: emp.name,
            toName: 'Monthly Salary Due ($dueDate)',
            originalAmount: monthlySal,
            commissionPercent: 0,
            commissionAmount: 0,
            myMoney: monthlySal,
            deductedAmount: monthlySal,
            receiverCredited: 0,
            amount: monthlySal,
            note: 'Salary due for completed period ($cycleLabel)',
            type: 'Salary Due',
            details: {
              'Employee': emp.name,
              'Period Completed': dueDate,
              'Monthly Salary': fmt(monthlySal),
              'Cycle': '#$cycleIndex',
            },
          );
          final fixedTx = LedgerTransaction(
            id: tx.id,
            date: tx.date,
            time: tx.time,
            timestamp: tx.timestamp,
            seqOrder: tx.seqOrder,
            from: TxEndpoint(tabId: 'employees', accountId: emp.id),
            to: TxEndpoint(tabId: 'salary_accrual', accountId: emp.id),
            fromName: tx.fromName,
            toName: tx.toName,
            originalAmount: tx.originalAmount,
            deductedAmount: tx.deductedAmount,
            myMoney: tx.myMoney,
            receiverCredited: 0,
            amount: tx.amount,
            note: tx.note,
            type: tx.type,
            details: tx.details,
          );
          transactions.add(fixedTx);
          newlyCreated.add(fixedTx);
        }

        emp.cyclesCompleted = cycleIndex;
        emp.lastAccruedDate = dueDate;
        emp.nextDueDate = addCycleDuration(dueDate, unit: unit, count: durVal, payDay: emp.payDay);
      }
    }

    recalculateAllBalancesAndSnapshots(accounts, transactions);
    return newlyCreated;
  }

  static ChartSeries getChartSeries({
    required String scope,
    required List<LedgerAccount> accounts,
    required List<LedgerTransaction> transactions,
    bool includeExpenses = false,
    bool includeCash = false,
  }) {
    const palette = [
      0xFF2563EB, 0xFF059669, 0xFFD97706, 0xFF7C3AED, 0xFF0891B2,
      0xFFDB2777, 0xFF16A34A, 0xFFEA580C, 0xFF4F46E5, 0xFF0D9488,
    ];

    if (scope == 'cash_tab') {
      final cashAccs = accounts.where((a) => a.tabId == 'cash').toList();
      final items = <ChartItem>[];
      for (int i = 0; i < cashAccs.length; i++) {
        final a = cashAccs[i];
        final raw = balance('cash', a.id, accounts, transactions);
        final eff = includeCash ? raw : 0.0;
        items.add(ChartItem(
          id: a.id,
          tabId: 'cash',
          name: a.name,
          sub: includeCash ? 'Cash Tab (Included)' : 'Cash Tab (Excluded in chart)',
          balance: eff,
          mag: eff.abs(),
          colorHex: eff < 0 ? 0xFFDC2626 : palette[i % palette.length],
        ));
      }
      items.sort((a, b) => b.mag.compareTo(a.mag));
      return ChartSeries(
        title: 'Cash Tab Balance',
        subtitle: includeCash ? 'Including Cash tab (${cashAccs.length} account(s))' : 'Cash tab toggled OFF',
        totalMag: items.fold(0.0, (s, x) => s + x.mag),
        netBal: items.fold(0.0, (s, x) => s + x.balance),
        items: items,
      );
    }

    if (scope == 'by_tab') {
      final items = <ChartItem>[];
      for (int i = 0; i < baseTabs.length; i++) {
        final t = baseTabs[i];
        final accs = accounts.where((a) => a.tabId == t.id).toList();
        final netBal = accs.fold(
          0.0,
          (s, a) => s + getEffectiveAccountBalance(t.id, a.id, accounts, transactions, includeExpenses: includeExpenses, includeCash: includeCash),
        );
        final absSum = accs.fold(
          0.0,
          (s, a) => s + getEffectiveAccountBalance(t.id, a.id, accounts, transactions, includeExpenses: includeExpenses, includeCash: includeCash).abs(),
        );
        if (absSum > 0 || accs.isNotEmpty) {
          final color = t.id == 'cash'
              ? 0xFF059669
              : (t.id == 'expenses' ? 0xFFDC2626 : (netBal < 0 ? 0xFFDC2626 : palette[i % palette.length]));
          items.add(ChartItem(
            id: t.id,
            tabId: t.id,
            name: t.name,
            sub: '${accs.length} account(s)',
            balance: netBal,
            mag: absSum,
            colorHex: color,
          ));
        }
      }
      items.sort((a, b) => b.mag.compareTo(a.mag));
      return ChartSeries(
        title: 'All Tabs Money Distribution',
        subtitle: 'Expenses: ${includeExpenses ? "ON" : "OFF"} · Cash: ${includeCash ? "ON" : "OFF"}',
        totalMag: items.fold(0.0, (s, x) => s + x.mag),
        netBal: items.fold(0.0, (s, x) => s + x.balance),
        items: items,
      );
    }

    final items = <ChartItem>[];
    for (int i = 0; i < accounts.length; i++) {
      final a = accounts[i];
      final eff = getEffectiveAccountBalance(
        a.tabId,
        a.id,
        accounts,
        transactions,
        includeExpenses: includeExpenses,
        includeCash: includeCash,
      );
      if (scope == 'positive' && !(eff > 0 && a.tabId != 'expenses')) continue;
      if (scope == 'negative' && !(eff < 0)) continue;
      items.add(ChartItem(
        id: a.id,
        tabId: a.tabId,
        name: a.name,
        sub: tabDisplayName(a.tabId),
        balance: eff,
        mag: eff.abs(),
        colorHex: eff < 0 ? 0xFFDC2626 : palette[i % palette.length],
      ));
    }
    items.sort((a, b) => b.mag.compareTo(a.mag));
    final title = scope == 'positive'
        ? 'Positive Account Balances'
        : (scope == 'negative' ? 'Negative Account Balances' : 'All Accounts Money');
    return ChartSeries(
      title: title,
      subtitle: 'Expenses: ${includeExpenses ? "ON" : "OFF"} · Cash: ${includeCash ? "ON" : "OFF"}',
      totalMag: items.fold(0.0, (s, x) => s + x.mag),
      netBal: items.fold(0.0, (s, x) => s + x.balance),
      items: items,
    );
  }
}
