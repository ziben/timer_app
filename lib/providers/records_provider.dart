import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import '../models/timer_record.dart';
import '../services/database_service.dart';

/// 统一管理计时记录与统计状态，确保各页面数据自动同步。
class RecordsProvider extends ChangeNotifier {
  RecordsProvider({DatabaseService? databaseService})
      : _databaseService = databaseService ?? DatabaseService.instance;

  final DatabaseService _databaseService;

  List<TimerRecord> _todayRecords = [];
  bool _isLoadingToday = false;
  String? _todayError;

  List<TimerRecord> _records = [];
  Map<String, List<TimerRecord>> _groupedRecords = {};
  bool _isLoadingRecords = false;
  String? _recordsError;
  String? _selectedDate;

  Map<String, int> _dailyStats = {};
  bool _isLoadingStats = false;
  String? _statsError;

  List<TimerRecord> get todayRecords => List.unmodifiable(_todayRecords);
  bool get isLoadingToday => _isLoadingToday;
  String? get todayError => _todayError;

  List<TimerRecord> get records => List.unmodifiable(_records);
  Map<String, List<TimerRecord>> get groupedRecords =>
      Map.unmodifiable(_groupedRecords);
  bool get isLoadingRecords => _isLoadingRecords;
  String? get recordsError => _recordsError;
  String? get selectedDate => _selectedDate;

  Map<String, int> get dailyStats => Map.unmodifiable(_dailyStats);
  bool get isLoadingStats => _isLoadingStats;
  String? get statsError => _statsError;

  Future<void> loadAll() async {
    await Future.wait([
      loadTodayRecords(),
      loadRecords(),
      loadStats(),
    ]);
  }

  Future<void> loadTodayRecords() async {
    _isLoadingToday = true;
    _todayError = null;
    notifyListeners();

    try {
      final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
      _todayRecords = await _databaseService.getRecordsByDate(today);
    } catch (error) {
      _todayError = '今天的记录加载失败，请稍后重试。';
      debugPrint('加载今日记录失败: $error');
    } finally {
      _isLoadingToday = false;
      notifyListeners();
    }
  }

  Future<void> loadRecords() async {
    _isLoadingRecords = true;
    _recordsError = null;
    notifyListeners();

    try {
      final fetched = _selectedDate != null
          ? await _databaseService.getRecordsByDate(_selectedDate!)
          : await _databaseService.getAllRecords();

      final grouped = <String, List<TimerRecord>>{};
      for (final record in fetched) {
        grouped.putIfAbsent(record.date, () => []).add(record);
      }

      _records = fetched;
      _groupedRecords = grouped;
    } catch (error) {
      _recordsError = '记录加载失败，请稍后重试。';
      debugPrint('加载记录失败: $error');
    } finally {
      _isLoadingRecords = false;
      notifyListeners();
    }
  }

  Future<void> setSelectedDate(String? date) async {
    _selectedDate = date;
    await loadRecords();
  }

  Future<void> loadStats() async {
    _isLoadingStats = true;
    _statsError = null;
    notifyListeners();

    try {
      _dailyStats = await _databaseService.getDailyStats();
    } catch (error) {
      _statsError = '统计数据加载失败，请稍后重试。';
      debugPrint('加载统计失败: $error');
    } finally {
      _isLoadingStats = false;
      notifyListeners();
    }
  }

  Future<bool> deleteRecord(int id) async {
    try {
      await _databaseService.deleteRecord(id);
      await loadAll();
      return true;
    } catch (error) {
      _recordsError = '删除记录失败，请稍后重试。';
      debugPrint('删除记录失败: $error');
      notifyListeners();
      return false;
    }
  }

  void clearTodayError() {
    _todayError = null;
    notifyListeners();
  }
}
