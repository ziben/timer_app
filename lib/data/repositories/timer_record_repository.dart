import '../../models/timer_record.dart';
import '../../services/database_service.dart';

/// 计时记录仓储接口，隔离数据访问实现与状态管理层。
abstract interface class TimerRecordRepository {
  Future<List<TimerRecord>> getAllRecords();
  Future<int> insertRecord(TimerRecord record);
  Future<void> deleteRecord(int id);
  Future<int> updateRecordTags(int id, List<String>? tags);
  Future<int> restoreRecord(TimerRecord record);
  Future<int> insertRecordsBatch(List<TimerRecord> records);
}

/// 基于 SQLite 的默认记录仓储实现。
class SqliteTimerRecordRepository implements TimerRecordRepository {
  SqliteTimerRecordRepository([DatabaseService? databaseService])
      : _databaseService = databaseService ?? DatabaseService.instance;

  final DatabaseService _databaseService;

  @override
  Future<List<TimerRecord>> getAllRecords() => _databaseService.getAllRecords();

  @override
  Future<int> insertRecord(TimerRecord record) =>
      _databaseService.insertRecord(record);

  @override
  Future<void> deleteRecord(int id) => _databaseService.deleteRecord(id);

  @override
  Future<int> updateRecordTags(int id, List<String>? tags) =>
      _databaseService.updateRecordTags(id, tags);

  @override
  Future<int> restoreRecord(TimerRecord record) =>
      _databaseService.restoreRecord(record);

  @override
  Future<int> insertRecordsBatch(List<TimerRecord> records) =>
      _databaseService.insertRecordsBatch(records);
}
