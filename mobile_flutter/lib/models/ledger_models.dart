import 'dart:convert';
import 'dart:math';

class TabMeta {
  final String id;
  final String name;
  final String
      type; // 'overview' | 'tree' | 'party' | 'saraf' | 'account' | 'users'

  const TabMeta({required this.id, required this.name, required this.type});
}

const List<TabMeta> baseTabs = [
  TabMeta(id: 'parties', name: 'Irani Parties', type: 'party'),
  TabMeta(id: 'saraf', name: 'Saraf', type: 'saraf'),
  TabMeta(id: 'myacc', name: 'My Acc', type: 'account'),
  TabMeta(id: 'commission', name: 'Commission Kar Acc', type: 'account'),
  TabMeta(id: 'cash', name: 'Cash', type: 'account'),
  TabMeta(id: 'supplier', name: 'Supplier', type: 'account'),
  TabMeta(id: 'transport', name: 'Transport', type: 'account'),
  TabMeta(id: 'clearing', name: 'Clearing', type: 'account'),
  TabMeta(id: 'company', name: 'Company', type: 'account'),
  TabMeta(id: 'waste', name: 'Offals', type: 'account'),
  TabMeta(id: 'expenses', name: 'Expenses', type: 'account'),
  TabMeta(id: 'employees', name: 'Employees', type: 'account'),
];

const List<TabMeta> controllableTabs = [
  TabMeta(id: 'overview', name: 'Overview', type: 'overview'),
  TabMeta(id: 'history_tree', name: 'History Tree', type: 'tree'),
  ...baseTabs,
];

String generateUid([String prefix = '']) {
  final ts =
      DateTime.now().millisecondsSinceEpoch.toRadixString(36).toUpperCase();
  const chars = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ';
  final rng = Random.secure();
  final rand = List.generate(4, (_) => chars[rng.nextInt(chars.length)]).join();
  return '$prefix$ts$rand';
}

String tabDisplayName(String? id) {
  if (id == null || id.isEmpty) return 'All Tabs';
  switch (id) {
    case 'external':
      return 'Cash / Direct Addition';
    case 'meat_supply':
      return 'Meat Supply / Deduction';
    case 'vehicle_dispatch':
      return 'Send to Vehicle / Deduction';
    case 'salary_accrual':
      return 'Monthly Salary Due';
    case 'company_process':
      return 'Company Process';
    case 'cash_consumed':
      return 'Consumed';
    case 'manage_users':
      return 'Manage Users';
    case 'overview':
      return 'Overview';
    case 'history_tree':
      return 'History Tree';
    default:
      for (final t in baseTabs) {
        if (t.id == id) return t.name;
      }
      return 'Unknown';
  }
}

class LedgerNotification {
  final String id;
  final String title;
  final String detail;
  final String tabId;
  final String createdAt;

  const LedgerNotification({
    required this.id,
    required this.title,
    required this.detail,
    required this.tabId,
    required this.createdAt,
  });

  factory LedgerNotification.fromJson(Map<String, dynamic> json) =>
      LedgerNotification(
        id: json['id'].toString(),
        title: json['title'].toString(),
        detail: json['detail'].toString(),
        tabId: (json['tabId'] ?? '').toString(),
        createdAt: json['createdAt'].toString(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'detail': detail,
        'tabId': tabId,
        'createdAt': createdAt,
      };
}

class AppUser {
  final String id;
  final String name;
  final String phone;
  final String role; // 'admin' | 'user'
  final bool active;
  final Map<String, String> permissions; // tabId -> 'hide' | 'view' | 'edit'

  AppUser({
    required this.id,
    required this.name,
    required this.phone,
    required this.role,
    required this.active,
    required this.permissions,
  });

  bool get isAdmin => role == 'admin';

  factory AppUser.fromJson(Map<String, dynamic> json) {
    final rawPerms = (json['permissions'] as Map?) ?? {};
    final perms = <String, String>{};
    rawPerms.forEach((k, v) {
      perms[k.toString()] = v.toString();
    });
    return AppUser(
      id: json['id'].toString(),
      name: json['name'].toString(),
      phone: json['phone'].toString(),
      role: (json['role'] ?? 'user').toString(),
      active: json['active'] != false,
      permissions: perms,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'phone': phone,
        'role': role,
        'active': active,
        'permissions': permissions,
      };
}

class LedgerAccount {
  String id;
  String tabId;
  String name;
  double opening;
  bool active;
  double monthlySalary;
  String startDate;
  int? payDay;
  String durationUnit;
  int durationValue;
  String nextDueDate;
  int cyclesCompleted;
  String lastAccruedDate;
  String deactivatedDate;
  String reactivatedDate;

  LedgerAccount({
    required this.id,
    required this.tabId,
    required this.name,
    this.opening = 0,
    this.active = true,
    this.monthlySalary = 0,
    this.startDate = '',
    this.payDay,
    this.durationUnit = 'month',
    this.durationValue = 1,
    this.nextDueDate = '',
    this.cyclesCompleted = 0,
    this.lastAccruedDate = '',
    this.deactivatedDate = '',
    this.reactivatedDate = '',
  });

  factory LedgerAccount.fromJson(Map<String, dynamic> json) => LedgerAccount(
        id: json['id'].toString(),
        tabId: (json['tab_id'] ?? json['tabId'] ?? '').toString(),
        name: (json['name'] ?? '').toString(),
        opening: (json['opening'] as num?)?.toDouble() ?? 0.0,
        active: json['active'] != false,
        monthlySalary: (json['monthlySalary'] as num?)?.toDouble() ?? 0.0,
        startDate: (json['startDate'] ?? '').toString(),
        payDay: json['payDay'] as int?,
        durationUnit: (json['durationUnit'] ?? 'month').toString(),
        durationValue: (json['durationValue'] as int?) ?? 1,
        nextDueDate: (json['nextDueDate'] ?? '').toString(),
        cyclesCompleted: (json['cyclesCompleted'] as int?) ?? 0,
        lastAccruedDate: (json['lastAccruedDate'] ?? '').toString(),
        deactivatedDate: (json['deactivatedDate'] ?? '').toString(),
        reactivatedDate: (json['reactivatedDate'] ?? '').toString(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'tab_id': tabId,
        'name': name,
        'opening': opening,
        'active': active,
        'monthlySalary': monthlySalary,
        'startDate': startDate,
        'payDay': payDay,
        'durationUnit': durationUnit,
        'durationValue': durationValue,
        'nextDueDate': nextDueDate,
        'cyclesCompleted': cyclesCompleted,
        'lastAccruedDate': lastAccruedDate,
        'deactivatedDate': deactivatedDate,
        'reactivatedDate': reactivatedDate,
      };
}

class TxEndpoint {
  final String tabId;
  final String accountId;

  const TxEndpoint({required this.tabId, required this.accountId});

  factory TxEndpoint.fromJson(Map<String, dynamic> json) => TxEndpoint(
        tabId: (json['tabId'] ?? '').toString(),
        accountId: (json['accountId'] ?? '').toString(),
      );

  Map<String, dynamic> toJson() => {'tabId': tabId, 'accountId': accountId};
}

class LedgerTransaction {
  String id;
  String date;
  String time;
  String timestamp;
  int seqOrder;
  TxEndpoint from;
  TxEndpoint to;
  String fromName;
  String toName;
  double originalAmount;
  double commissionPercent;
  double commissionAmount;
  double myMoney;
  double deductedAmount;
  double receiverCredited;
  double amount;
  double senderBefore;
  double senderAfter;
  double receiverBefore;
  double receiverAfter;
  String note;
  String type;
  Map<String, dynamic> details;

  LedgerTransaction({
    required this.id,
    required this.date,
    required this.time,
    required this.timestamp,
    this.seqOrder = 0,
    required this.from,
    required this.to,
    required this.fromName,
    required this.toName,
    required this.originalAmount,
    this.commissionPercent = 0,
    this.commissionAmount = 0,
    this.myMoney = 0,
    this.deductedAmount = 0,
    this.receiverCredited = 0,
    required this.amount,
    this.senderBefore = 0,
    this.senderAfter = 0,
    this.receiverBefore = 0,
    this.receiverAfter = 0,
    this.note = '',
    this.type = 'Transfer',
    this.details = const {},
  });

  factory LedgerTransaction.fromJson(Map<String, dynamic> json) {
    final rawDetails = json['details'];
    Map<String, dynamic> detMap = {};
    if (rawDetails is Map) {
      detMap = rawDetails.map((k, v) => MapEntry(k.toString(), v));
    } else if (rawDetails is String && rawDetails.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawDetails);
        if (decoded is Map) {
          detMap = decoded.map((k, v) => MapEntry(k.toString(), v));
        }
      } catch (_) {}
    }

    return LedgerTransaction(
      id: json['id'].toString(),
      date: (json['date'] ?? '').toString(),
      time: (json['time'] ?? '').toString(),
      timestamp: (json['timestamp'] ?? '').toString(),
      seqOrder: (json['seq_order'] as int?) ?? 0,
      from: TxEndpoint.fromJson(Map<String, dynamic>.from(json['from'] ?? {})),
      to: TxEndpoint.fromJson(Map<String, dynamic>.from(json['to'] ?? {})),
      fromName: (json['fromName'] ?? '').toString(),
      toName: (json['toName'] ?? '').toString(),
      originalAmount: (json['originalAmount'] as num?)?.toDouble() ?? 0.0,
      commissionPercent: (json['commissionPercent'] as num?)?.toDouble() ?? 0.0,
      commissionAmount: (json['commissionAmount'] as num?)?.toDouble() ?? 0.0,
      myMoney: (json['myMoney'] as num?)?.toDouble() ?? 0.0,
      deductedAmount: (json['deductedAmount'] as num?)?.toDouble() ?? 0.0,
      receiverCredited: (json['receiverCredited'] as num?)?.toDouble() ?? 0.0,
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      senderBefore: (json['senderBefore'] as num?)?.toDouble() ?? 0.0,
      senderAfter: (json['senderAfter'] as num?)?.toDouble() ?? 0.0,
      receiverBefore: (json['receiverBefore'] as num?)?.toDouble() ?? 0.0,
      receiverAfter: (json['receiverAfter'] as num?)?.toDouble() ?? 0.0,
      note: (json['note'] ?? '').toString(),
      type: (json['type'] ?? 'Transfer').toString(),
      details: detMap,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date,
        'time': time,
        'timestamp': timestamp,
        'seq_order': seqOrder,
        'from': from.toJson(),
        'to': to.toJson(),
        'fromName': fromName,
        'toName': toName,
        'originalAmount': originalAmount,
        'commissionPercent': commissionPercent,
        'commissionAmount': commissionAmount,
        'myMoney': myMoney,
        'deductedAmount': deductedAmount,
        'receiverCredited': receiverCredited,
        'amount': amount,
        'senderBefore': senderBefore,
        'senderAfter': senderAfter,
        'receiverBefore': receiverBefore,
        'receiverAfter': receiverAfter,
        'note': note,
        'type': type,
        'details': details,
      };
}

class BrandConfig {
  String logoBase64;
  int logoSize;
  String simDate;

  BrandConfig({
    this.logoBase64 = '',
    this.logoSize = 36,
    this.simDate = '',
  });

  factory BrandConfig.fromJson(Map<String, dynamic> json) => BrandConfig(
        logoBase64: (json['logoBase64'] ?? '').toString(),
        logoSize: (json['logoSize'] as int?) ?? 36,
        simDate: (json['simDate'] ?? '').toString(),
      );

  Map<String, dynamic> toJson() => {
        'logoBase64': logoBase64,
        'logoSize': logoSize,
        'simDate': simDate,
      };
}

class SyncQueueItem {
  final String clientOpId;
  final String entityType; // 'account' | 'transaction' | 'brand'
  final String entityId;
  final String action; // 'upsert' | 'delete'
  final Map<String, dynamic> payload;
  final String createdAt;

  SyncQueueItem({
    required this.clientOpId,
    required this.entityType,
    required this.entityId,
    required this.action,
    required this.payload,
    required this.createdAt,
  });

  Map<String, dynamic> toApiJson() => {
        'clientOpId': clientOpId,
        'entityType': entityType,
        'entityId': entityId,
        'action': action,
        'payload': payload,
      };
}
