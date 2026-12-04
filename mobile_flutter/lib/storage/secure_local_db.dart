import 'dart:convert';
import 'dart:math';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';
import '../models/ledger_models.dart';

/// Encrypted local SQLite storage using SQLCipher (AES-256) with the database
/// passphrase generated randomly and stored inside Android Keystore / iOS Keychain.
class SecureLocalDb {
  static const _dbName = 'haji_ali_akbar_ledger_enc.db';
  static const _keyStorageKey = 'ledger_sqlcipher_passphrase_v1';
  static const _accessTokenKey = 'jwt_access_token';
  static const _refreshTokenKey = 'jwt_refresh_token';
  static const _sessionUserKey = 'session_user_json';
  static const _lastSyncedUserKey = 'last_synced_user_id';

  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  Database? _db;

  Future<String> _getOrCreateDbPassword() async {
    String? existing = await _secureStorage.read(key: _keyStorageKey);
    if (existing != null && existing.isNotEmpty) {
      return existing;
    }
    final rng = Random.secure();
    final bytes = List<int>.generate(32, (_) => rng.nextInt(256));
    final generated = base64UrlEncode(bytes);
    await _secureStorage.write(key: _keyStorageKey, value: generated);
    return generated;
  }

  Future<Database> get database async {
    if (_db != null && _db!.isOpen) return _db!;
    final dbDir = await getDatabasesPath();
    final dbPath = join(dbDir, _dbName);
    final password = await _getOrCreateDbPassword();

    _db = await openDatabase(
      dbPath,
      password: password,
      version: 3,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE accounts (
            id TEXT PRIMARY KEY,
            tab_id TEXT NOT NULL,
            data_json TEXT NOT NULL,
            updated_at TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE transactions (
            id TEXT PRIMARY KEY,
            seq_order INTEGER NOT NULL,
            timestamp TEXT NOT NULL,
            data_json TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE users_cache (
            id TEXT PRIMARY KEY,
            data_json TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE brand_config (
            id INTEGER PRIMARY KEY,
            data_json TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE sync_queue (
            client_op_id TEXT PRIMARY KEY,
            entity_type TEXT NOT NULL,
            entity_id TEXT NOT NULL,
            action TEXT NOT NULL,
            payload_json TEXT NOT NULL,
            created_at TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE notifications (
            id TEXT PRIMARY KEY,
            created_at TEXT NOT NULL,
            data_json TEXT NOT NULL,
            is_read INTEGER NOT NULL DEFAULT 0
          )
        ''');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute('''
            CREATE TABLE notifications (
              id TEXT PRIMARY KEY,
              created_at TEXT NOT NULL,
              data_json TEXT NOT NULL,
              is_read INTEGER NOT NULL DEFAULT 0
            )
          ''');
        }
        if (oldVersion >= 2 && oldVersion < 3) {
          await db.execute(
              'ALTER TABLE notifications ADD COLUMN is_read INTEGER NOT NULL DEFAULT 0');
        }
        if (oldVersion < 3) {
          await db.execute('UPDATE notifications SET is_read = 1');
        }
      },
    );
    return _db!;
  }

  // Secure JWT & Session persistence (in OS Keystore/Keychain)
  Future<void> saveTokens(String access, String refresh) async {
    await _secureStorage.write(key: _accessTokenKey, value: access);
    await _secureStorage.write(key: _refreshTokenKey, value: refresh);
  }

  Future<String?> getAccessToken() => _secureStorage.read(key: _accessTokenKey);
  Future<String?> getRefreshToken() =>
      _secureStorage.read(key: _refreshTokenKey);

  Future<void> saveSessionUser(AppUser user) async {
    await _secureStorage.write(
        key: _sessionUserKey, value: jsonEncode(user.toJson()));
  }

  Future<AppUser?> getSessionUser() async {
    final raw = await _secureStorage.read(key: _sessionUserKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      return AppUser.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<String?> getLastSyncedUserId() =>
      _secureStorage.read(key: _lastSyncedUserKey);

  Future<void> markUserSynced(String userId) =>
      _secureStorage.write(key: _lastSyncedUserKey, value: userId);

  Future<void> clearAuthAndSensitiveCache() async {
    await _secureStorage.delete(key: _accessTokenKey);
    await _secureStorage.delete(key: _refreshTokenKey);
    await _secureStorage.delete(key: _sessionUserKey);
    await _secureStorage.delete(key: _lastSyncedUserKey);
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('accounts');
      await txn.delete('transactions');
      await txn.delete('users_cache');
      await txn.delete('brand_config');
      await txn.delete('sync_queue');
      await txn.delete('notifications');
    });
  }

  Future<void> replaceAllSyncedData({
    required List<LedgerAccount> accounts,
    required List<LedgerTransaction> transactions,
    required BrandConfig brand,
    List<AppUser>? users,
  }) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('accounts');
      await txn.delete('transactions');
      for (final a in accounts) {
        await txn.insert('accounts', {
          'id': a.id,
          'tab_id': a.tabId,
          'data_json': jsonEncode(a.toJson()),
          'updated_at': DateTime.now().toIso8601String(),
        });
      }
      for (int i = 0; i < transactions.length; i++) {
        final tx = transactions[i];
        await txn.insert('transactions', {
          'id': tx.id,
          'seq_order': tx.seqOrder > 0 ? tx.seqOrder : (i + 1),
          'timestamp': tx.timestamp,
          'data_json': jsonEncode(tx.toJson()),
        });
      }
      await txn.insert(
        'brand_config',
        {'id': 1, 'data_json': jsonEncode(brand.toJson())},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      if (users != null) {
        await txn.delete('users_cache');
        for (final u in users) {
          await txn.insert('users_cache', {
            'id': u.id,
            'data_json': jsonEncode(u.toJson()),
          });
        }
      }
    });
  }

  Future<List<LedgerAccount>> loadAccounts() async {
    final db = await database;
    final rows = await db.query('accounts');
    return rows
        .map((r) => LedgerAccount.fromJson(
            jsonDecode(r['data_json'] as String) as Map<String, dynamic>))
        .toList();
  }

  Future<List<LedgerTransaction>> loadTransactions() async {
    final db = await database;
    final rows =
        await db.query('transactions', orderBy: 'seq_order ASC, timestamp ASC');
    return rows
        .map((r) => LedgerTransaction.fromJson(
            jsonDecode(r['data_json'] as String) as Map<String, dynamic>))
        .toList();
  }

  Future<BrandConfig> loadBrandConfig() async {
    final db = await database;
    final rows = await db.query('brand_config', where: 'id = 1');
    if (rows.isEmpty) return BrandConfig();
    return BrandConfig.fromJson(
        jsonDecode(rows.first['data_json'] as String) as Map<String, dynamic>);
  }

  Future<List<AppUser>> loadUsersCache() async {
    final db = await database;
    final rows = await db.query('users_cache');
    return rows
        .map((r) => AppUser.fromJson(
            jsonDecode(r['data_json'] as String) as Map<String, dynamic>))
        .toList();
  }

  Future<void> saveLocalState({
    required List<LedgerAccount> accounts,
    required List<LedgerTransaction> transactions,
    required BrandConfig brand,
  }) async {
    await replaceAllSyncedData(
        accounts: accounts, transactions: transactions, brand: brand);
  }

  Future<void> enqueueSyncOp(SyncQueueItem item) async {
    final db = await database;
    await db.insert(
      'sync_queue',
      {
        'client_op_id': item.clientOpId,
        'entity_type': item.entityType,
        'entity_id': item.entityId,
        'action': item.action,
        'payload_json': jsonEncode(item.payload),
        'created_at': item.createdAt,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<SyncQueueItem>> getPendingSyncOps() async {
    final db = await database;
    final rows = await db.query('sync_queue', orderBy: 'created_at ASC');
    return rows.map((r) {
      return SyncQueueItem(
        clientOpId: r['client_op_id'] as String,
        entityType: r['entity_type'] as String,
        entityId: r['entity_id'] as String,
        action: r['action'] as String,
        payload: Map<String, dynamic>.from(
            jsonDecode(r['payload_json'] as String) as Map),
        createdAt: r['created_at'] as String,
      );
    }).toList();
  }

  Future<void> removeSyncOps(List<String> clientOpIds) async {
    if (clientOpIds.isEmpty) return;
    final db = await database;
    final placeholders = List.filled(clientOpIds.length, '?').join(',');
    await db.delete('sync_queue',
        where: 'client_op_id IN ($placeholders)', whereArgs: clientOpIds);
  }

  Future<bool> addNotification(LedgerNotification notification) async {
    final db = await database;
    final existing = await db.query(
      'notifications',
      columns: ['id'],
      where: 'id = ?',
      whereArgs: [notification.id],
      limit: 1,
    );
    if (existing.isNotEmpty) return false;

    await db.insert(
      'notifications',
      {
        'id': notification.id,
        'created_at': notification.createdAt,
        'data_json': jsonEncode(notification.toJson()),
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
    return true;
  }

  Future<List<LedgerNotification>> loadNotifications() async {
    final db = await database;
    final rows = await db.query('notifications',
        where: 'is_read = 0', orderBy: 'created_at DESC');
    return rows
        .map((row) => LedgerNotification.fromJson(
            jsonDecode(row['data_json'] as String) as Map<String, dynamic>))
        .toList();
  }

  Future<void> dismissNotification(String id) async {
    final db = await database;
    await db.update(
      'notifications',
      {'is_read': 1},
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}
