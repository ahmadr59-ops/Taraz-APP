import 'dart:convert';
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_sqlcipher/sqflite.dart';

import '../domain/models.dart';
import 'storage_driver.dart';

TarazStorageDriver createDriver() => NativeSqlCipherStorageDriver();

class NativeSqlCipherStorageDriver implements TarazStorageDriver {
  static const String _dbFileName = 'taraz_vault.db';
  static const String _keyName = 'taraz_db_aes_key_v1';

  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  Database? _db;

  Future<String> _getOrCreateDbPassword() async {
    var existing = await _secureStorage.read(key: _keyName);
    if (existing != null && existing.length >= 32) {
      return existing;
    }
    final rng = Random.secure();
    final bytes = List<int>.generate(32, (_) => rng.nextInt(256));
    existing = base64UrlEncode(bytes);
    await _secureStorage.write(key: _keyName, value: existing);
    return existing;
  }

  @override
  Future<void> init() async {
    if (_db != null && _db!.isOpen) return;
    final dbDir = await getDatabasesPath();
    final dbPath = p.join(dbDir, _dbFileName);
    final password = await _getOrCreateDbPassword();

    _db = await openDatabase(
      dbPath,
      password: password,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE IF NOT EXISTS app_kv (
            k TEXT PRIMARY KEY,
            v TEXT NOT NULL,
            updated_at INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE IF NOT EXISTS accounts (
            id TEXT PRIMARY KEY,
            institution TEXT NOT NULL,
            kind TEXT NOT NULL,
            currency TEXT NOT NULL,
            archived INTEGER NOT NULL,
            payload TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE IF NOT EXISTS transactions (
            id TEXT PRIMARY KEY,
            account_id TEXT,
            direction TEXT NOT NULL,
            nature TEXT NOT NULL,
            amount INTEGER NOT NULL,
            date_int INTEGER NOT NULL,
            payload TEXT NOT NULL
          )
        ''');
        await db.execute('CREATE INDEX IF NOT EXISTS idx_tx_date ON transactions(date_int DESC)');
        await db.execute('CREATE INDEX IF NOT EXISTS idx_tx_acc ON transactions(account_id)');
      },
    );
  }

  Future<Database> _ensureDb() async {
    if (_db == null || !_db!.isOpen) {
      await init();
    }
    return _db!;
  }

  @override
  Future<TarazState?> loadState() async {
    final db = await _ensureDb();
    final rows = await db.query('app_kv', where: 'k = ?', whereArgs: <Object>['main_state']);
    if (rows.isEmpty) return null;
    final raw = rows.first['v'] as String?;
    if (raw == null || raw.isEmpty) return null;
    final map = jsonDecode(raw) as Map<String, dynamic>;
    return TarazState.fromJson(map);
  }

  @override
  Future<void> saveState(TarazState state) async {
    final db = await _ensureDb();
    final now = DateTime.now().millisecondsSinceEpoch;
    final withTs = state.copyWith(savedAtMs: now);
    final encoded = jsonEncode(withTs.toJson());

    await db.transaction((txn) async {
      await txn.insert(
        'app_kv',
        <String, Object?>{'k': 'main_state', 'v': encoded, 'updated_at': now},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      // Keep normalized indexed tables synchronized for fast native audit & integrity
      await txn.delete('accounts');
      for (final acc in withTs.accounts) {
        await txn.insert(
          'accounts',
          <String, Object?>{
            'id': acc.id,
            'institution': acc.institution,
            'kind': acc.kind.wire,
            'currency': acc.currency,
            'archived': acc.archived ? 1 : 0,
            'payload': jsonEncode(acc.toJson()),
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      await txn.delete('transactions');
      for (final tx in withTs.transactions) {
        await txn.insert(
          'transactions',
          <String, Object?>{
            'id': tx.id,
            'account_id': tx.accountId,
            'direction': tx.direction.wire,
            'nature': tx.nature.wire,
            'amount': tx.amount,
            'date_int': tx.date.toCompactInt(),
            'payload': jsonEncode(tx.toJson()),
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  @override
  Future<TarazState?> loadRestoreSnapshot() async {
    final db = await _ensureDb();
    final rows = await db.query('app_kv', where: 'k = ?', whereArgs: <Object>['before_restore']);
    if (rows.isEmpty) return null;
    final raw = rows.first['v'] as String?;
    if (raw == null || raw.isEmpty) return null;
    return TarazState.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  @override
  Future<void> saveRestoreSnapshot(TarazState state) async {
    final db = await _ensureDb();
    await db.insert(
      'app_kv',
      <String, Object?>{
        'k': 'before_restore',
        'v': jsonEncode(state.toJson()),
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> clearAll() async {
    final db = await _ensureDb();
    await db.transaction((txn) async {
      await txn.delete('app_kv');
      await txn.delete('accounts');
      await txn.delete('transactions');
    });
  }
}
