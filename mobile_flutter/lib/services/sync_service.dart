import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import '../models/ledger_models.dart';
import '../storage/secure_local_db.dart';
import 'api_client.dart';

class SyncResult {
  final bool online;
  final int pushedCount;
  final Map<String, dynamic>? pullPayload;
  final String? error;

  SyncResult({required this.online, this.pushedCount = 0, this.pullPayload, this.error});
}

class SyncService {
  final SecureLocalDb _localDb;
  final ApiClient _api;
  StreamSubscription<List<ConnectivityResult>>? _connSub;
  bool _syncing = false;

  SyncService(this._localDb, this._api);

  Future<bool> hasInternet() async {
    final results = await Connectivity().checkConnectivity();
    return results.any((r) => r != ConnectivityResult.none);
  }

  void startListening(void Function(bool isOnline) onConnectivityChanged) {
    _connSub?.cancel();
    _connSub = Connectivity().onConnectivityChanged.listen((results) {
      final online = results.any((r) => r != ConnectivityResult.none);
      onConnectivityChanged(online);
    });
  }

  void dispose() {
    _connSub?.cancel();
  }

  /// Pushes queued offline operations first, then pulls authoritative server state
  /// and saves it to encrypted local SQLite storage.
  Future<SyncResult> syncNow() async {
    if (_syncing) return SyncResult(online: true);
    final online = await hasInternet();
    if (!online) {
      return SyncResult(online: false);
    }

    _syncing = true;
    try {
      int pushed = 0;
      final pending = await _localDb.getPendingSyncOps();
      if (pending.isNotEmpty) {
        final pushResp = await _api.syncPush(pending.map((e) => e.toApiJson()).toList());
        final results = (pushResp['results'] as List?) ?? [];
        final doneIds = <String>[];
        for (final r in results) {
          final status = r['status']?.toString() ?? '';
          if (status == 'synced' || status == 'already_synced' || status == 'rejected') {
            doneIds.add(r['clientOpId'].toString());
            if (status == 'synced') pushed++;
          }
        }
        await _localDb.removeSyncOps(doneIds);
      }

      final pull = await _api.syncPull();
      final user = AppUser.fromJson(Map<String, dynamic>.from(pull['user'] as Map));
      await _localDb.saveSessionUser(user);

      final accounts = ((pull['accounts'] as List?) ?? [])
          .map((e) => LedgerAccount.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      final txs = ((pull['transactions'] as List?) ?? [])
          .map((e) => LedgerTransaction.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      final brand = BrandConfig.fromJson(Map<String, dynamic>.from((pull['brand'] as Map?) ?? {}));
      final users = pull['users'] != null
          ? (pull['users'] as List).map((e) => AppUser.fromJson(Map<String, dynamic>.from(e as Map))).toList()
          : null;

      await _localDb.replaceAllSyncedData(
        accounts: accounts,
        transactions: txs,
        brand: brand,
        users: users,
      );

      return SyncResult(online: true, pushedCount: pushed, pullPayload: pull);
    } catch (err) {
      return SyncResult(online: true, error: err.toString());
    } finally {
      _syncing = false;
    }
  }
}
