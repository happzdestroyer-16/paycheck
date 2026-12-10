import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import '../models/transaction_record.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;
  String? _testPath;
  // Web has no sqlite (dart:ffi / file system) -> keep records in memory.
  final List<Map<String, Object?>> _mem = [];
  int _memId = 0;

  DatabaseHelper._init();

  @visibleForTesting
  static void setTestDatabasePath(String? path) {
    _database = null;
    instance._testPath = path;
  }

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB(_testPath ?? 'paycheck_transactions.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    String path;
    if (_testPath != null) {
      path = _testPath!;
    } else {
      final dbPath = await getDatabasesPath();
      path = join(dbPath, filePath);
    }

    return await openDatabase(
      path,
      version: 1,
      onCreate: _createDB,
    );
  }

  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE transactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        transactionId TEXT NOT NULL,
        amount REAL NOT NULL,
        date TEXT NOT NULL,
        senderName TEXT NOT NULL,
        receiverName TEXT NOT NULL,
        paymentApp TEXT NOT NULL,
        riskScore REAL NOT NULL,
        status TEXT NOT NULL,
        tamperFlags TEXT NOT NULL,
        imagePath TEXT NOT NULL,
        timestamp TEXT NOT NULL
      )
    ''');
  }

  Future<int> insertTransaction(TransactionRecord record) async {
    if (kIsWeb) {
      final m = Map<String, Object?>.from(record.toMap());
      m['id'] = ++_memId;
      _mem.add(m);
      return _memId;
    }
    final db = await instance.database;
    return await db.insert(
      'transactions',
      record.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<TransactionRecord?> checkDuplicate(String transactionId) async {
    if (transactionId.isEmpty || transactionId == 'NOT_DETECTED') return null;
    if (kIsWeb) {
      for (final m in _mem) {
        if (m['transactionId'] == transactionId) return TransactionRecord.fromMap(m);
      }
      return null;
    }
    final db = await instance.database;

    final result = await db.query(
      'transactions',
      where: 'transactionId = ?',
      whereArgs: [transactionId],
      limit: 1,
    );

    if (result.isNotEmpty) {
      return TransactionRecord.fromMap(result.first);
    }
    return null;
  }

  Future<List<TransactionRecord>> getAllTransactions() async {
    if (kIsWeb) {
      final l = _mem.map(TransactionRecord.fromMap).toList();
      return l.reversed.toList();
    }
    final db = await instance.database;
    final result = await db.query('transactions', orderBy: 'timestamp DESC');
    return result.map((json) => TransactionRecord.fromMap(json)).toList();
  }

  Future<Map<String, int>> getStats() async {
    final List<TransactionRecord> records;
    if (kIsWeb) {
      records = _mem.map(TransactionRecord.fromMap).toList();
    } else {
      final db = await instance.database;
      final result = await db.query('transactions');
      records = result.map((json) => TransactionRecord.fromMap(json)).toList();
    }

    int total = records.length;
    int verified = records.where((r) => r.status == VerificationStatus.verified).length;
    int suspicious = records.where((r) => r.status == VerificationStatus.suspicious).length;
    int duplicate = records.where((r) => r.status == VerificationStatus.duplicate).length;
    int pending = records.where((r) => r.status == VerificationStatus.pending).length;
    int highRisk = records.where((r) => r.status == VerificationStatus.highRisk).length;

    return {
      'total': total,
      'verified': verified,
      'suspicious': suspicious,
      'duplicate': duplicate,
      'pending': pending,
      'highRisk': highRisk,
    };
  }

  Future<int> deleteTransaction(int id) async {
    if (kIsWeb) {
      _mem.removeWhere((m) => m['id'] == id);
      return 1;
    }
    final db = await instance.database;
    return await db.delete('transactions', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> clearAll() async {
    if (kIsWeb) {
      _mem.clear();
      return;
    }
    final db = await instance.database;
    await db.delete('transactions');
  }
}
