import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../models/timer_record.dart';

/// 数据库服务类
///
/// 提供SQLite数据库的初始化和基本CRUD操作。
/// 使用单例模式确保全局只有一个数据库连接实例。
class DatabaseService {
  static final DatabaseService _instance = DatabaseService._internal();

  /// 获取 DatabaseService 的单例实例
  factory DatabaseService() => _instance;

  DatabaseService._internal();

  /// 静态方式获取单例实例（方便 Provider 使用）
  static DatabaseService get instance => _instance;

  Database? _database;
  Future<Database>? _initFuture;

  @visibleForTesting
  String? databasePathOverride;

  /// 获取数据库实例
  ///
  /// 如果数据库未初始化，会自动调用 [_initDatabase] 进行初始化
  Future<Database> get database async {
    if (_database != null) return _database!;
    _initFuture ??= _initDatabase().then((db) {
      _database = db;
      return db;
    }).catchError((Object error, StackTrace stackTrace) {
      _initFuture = null;
      throw error;
    });
    return _initFuture!;
  }

  /// 初始化数据库
  Future<Database> _initDatabase() async {
    try {
      final path =
          databasePathOverride ?? join(await getDatabasesPath(), 'timer_app.db');
      if (kDebugMode) {
        debugPrint('Database path: $path');
      }

      return await openDatabase(
        path,
        version: 2,
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
        onOpen: (db) => _onOpen(db, isInMemory: path == ':memory:'),
      );
    } catch (e, stackTrace) {
      if (kDebugMode) {
        debugPrint('数据库初始化失败: $e\n$stackTrace');
      }
      rethrow;
    }
  }

  Future<void> _onOpen(Database db, {required bool isInMemory}) async {
    if (!isInMemory) {
      try {
        await db.rawQuery('PRAGMA journal_mode = WAL');
        await db.execute('PRAGMA synchronous = NORMAL');
        await db.execute('PRAGMA temp_store = MEMORY');
      } catch (e) {
        if (kDebugMode) {
          debugPrint('SQLite WAL 配置跳过: $e');
        }
      }
    }
    try {
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_date_startTime ON timer_records(date, startTime DESC)',
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('复合索引创建跳过: $e');
      }
    }
  }

  /// 创建数据库表
  Future<void> _onCreate(Database db, int version) async {
    try {
      await db.execute('''
        CREATE TABLE timer_records(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          startTime INTEGER NOT NULL,
          endTime INTEGER,
          duration INTEGER NOT NULL,
          tags TEXT,
          date TEXT NOT NULL
        )
      ''');

      await db.execute('CREATE INDEX idx_date ON timer_records(date)');
      await db
          .execute('CREATE INDEX idx_startTime ON timer_records(startTime)');
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_date_startTime ON timer_records(date, startTime DESC)',
      );
    } catch (e, stackTrace) {
      if (kDebugMode) {
        debugPrint('创建数据库表失败: $e\n$stackTrace');
      }
      rethrow;
    }
  }

  /// 升级数据库
  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    try {
      if (oldVersion < 2) {
        await db.execute('ALTER TABLE timer_records ADD COLUMN tags TEXT');
        await db.execute('UPDATE timer_records SET tags = description');
      }
    } catch (e, stackTrace) {
      if (kDebugMode) {
        debugPrint('数据库升级失败: $e\n$stackTrace');
      }
      rethrow;
    }
  }

  /// 插入记录
  Future<int> insertRecord(TimerRecord record) async {
    try {
      final db = await database;
      return await db.insert('timer_records', record.toMap());
    } catch (e, stackTrace) {
      if (kDebugMode) {
        debugPrint('插入记录失败: $e\n$stackTrace');
      }
      rethrow;
    }
  }

  /// 按日期查询记录
  Future<List<TimerRecord>> getRecordsByDate(String date) async {
    try {
      final db = await database;
      final List<Map<String, dynamic>> maps = await db.query(
        'timer_records',
        where: 'date = ?',
        whereArgs: [date],
        orderBy: 'startTime DESC',
      );

      return List.generate(maps.length, (i) => TimerRecord.fromMap(maps[i]));
    } catch (e, stackTrace) {
      if (kDebugMode) {
        debugPrint('查询记录失败: $e\n$stackTrace');
      }
      rethrow;
    }
  }

  /// 获取所有记录
  Future<List<TimerRecord>> getAllRecords() async {
    try {
      final db = await database;
      final List<Map<String, dynamic>> maps = await db.query(
        'timer_records',
        orderBy: 'startTime DESC',
      );

      return List.generate(maps.length, (i) => TimerRecord.fromMap(maps[i]));
    } catch (e, stackTrace) {
      if (kDebugMode) {
        debugPrint('查询所有记录失败: $e\n$stackTrace');
      }
      rethrow;
    }
  }

  /// 获取每日统计
  Future<Map<String, int>> getDailyStats() async {
    try {
      final db = await database;
      final List<Map<String, dynamic>> result = await db.rawQuery('''
        SELECT date, SUM(duration) as totalDuration
        FROM timer_records
        GROUP BY date
        ORDER BY date DESC
      ''');

      final stats = <String, int>{};
      for (final row in result) {
        final date = row['date'] as String?;
        final duration = row['totalDuration'] as int?;
        if (date != null && duration != null) {
          stats[date] = duration;
        }
      }
      return stats;
    } catch (e, stackTrace) {
      if (kDebugMode) {
        debugPrint('获取每日统计失败: $e\n$stackTrace');
      }
      rethrow;
    }
  }

  /// 删除记录
  Future<void> deleteRecord(int id) async {
    try {
      final db = await database;
      await db.delete(
        'timer_records',
        where: 'id = ?',
        whereArgs: [id],
      );
    } catch (e, stackTrace) {
      if (kDebugMode) {
        debugPrint('删除记录失败: $e\n$stackTrace');
      }
      rethrow;
    }
  }

  /// 更新记录标签
  Future<int> updateRecordTags(int id, List<String>? tags) async {
    try {
      final db = await database;
      final encoded = (tags != null && tags.isNotEmpty) ? jsonEncode(tags) : null;
      return await db.update(
        'timer_records',
        {'tags': encoded},
        where: 'id = ?',
        whereArgs: [id],
      );
    } catch (e, stackTrace) {
      if (kDebugMode) {
        debugPrint('更新记录标签失败: $e\n$stackTrace');
      }
      rethrow;
    }
  }

  /// 恢复已删除的记录
  Future<int> restoreRecord(TimerRecord record) async {
    try {
      final db = await database;
      return await db.insert(
        'timer_records',
        record.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (e, stackTrace) {
      if (kDebugMode) {
        debugPrint('恢复记录失败: $e\n$stackTrace');
      }
      rethrow;
    }
  }

  /// 批量插入记录（事务写入，自动分配新 ID）
  Future<int> insertRecordsBatch(List<TimerRecord> records) async {
    if (records.isEmpty) return 0;
    try {
      final db = await database;
      await db.transaction((txn) async {
        final batch = txn.batch();
        for (final record in records) {
          final data = Map<String, dynamic>.from(record.toMap())..remove('id');
          batch.insert('timer_records', data);
        }
        await batch.commit(noResult: true);
      });
      return records.length;
    } catch (e, stackTrace) {
      if (kDebugMode) {
        debugPrint('批量插入记录失败: $e\n$stackTrace');
      }
      rethrow;
    }
  }

  /// 关闭数据库连接
  Future<void> close() async {
    _initFuture = null;
    if (_database != null) {
      await _database!.close();
      _database = null;
    }
  }
}
