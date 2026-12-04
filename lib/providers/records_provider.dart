import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import '../models/timer_record.dart';
import '../services/database_service.dart';

/// 统一管理计时记录与统计状态，确保各页面数据自动同步。
class RecordsProvider extends ChangeNotifier {
  RecordsProvider({DatabaseService? databaseService})
      : _databaseService = databaseService ?? DatabaseService.instance;

  final DatabaseService _databaseService;
  bool _disposed = false;

  List<TimerRecord> _todayRecords = [];
  bool _isLoadingToday = false;
  bool _hasLoadedToday = false;
  String? _todayError;

  List<TimerRecord> _records = [];
  Map<String, List<TimerRecord>> _groupedRecords = {};
  bool _isLoadingRecords = false;
  bool _hasLoadedRecords = false;
  String? _recordsError;
  String? _selectedDate;

  Map<String, int> _dailyStats = {};
  bool _isLoadingStats = false;
  bool _hasLoadedStats = false;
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

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  Future<void> _fetchTodayRecords() async {
    try {
      final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
      _todayRecords = await _databaseService.getRecordsByDate(today);
      _todayError = null;
    } catch (error) {
      _todayError = '今天的记录加载失败，请稍后重试。';
      debugPrint('加载今日记录失败: $error');
    } finally {
      _hasLoadedToday = true;
      _isLoadingToday = false;
    }
  }

  Future<void> _fetchRecords() async {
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
      _recordsError = null;
    } catch (error) {
      _recordsError = '记录加载失败，请稍后重试。';
      debugPrint('加载记录失败: $error');
    } finally {
      _hasLoadedRecords = true;
      _isLoadingRecords = false;
    }
  }

  Future<void> _fetchStats() async {
    try {
      _dailyStats = await _databaseService.getDailyStats();
      _statsError = null;
    } catch (error) {
      _statsError = '统计数据加载失败，请稍后重试。';
      debugPrint('加载统计失败: $error');
    } finally {
      _hasLoadedStats = true;
      _isLoadingStats = false;
    }
  }

  Future<void> loadAll({bool silent = false}) async {
    var shouldShowLoading = false;
    if (!silent) {
      if (!_hasLoadedToday) {
        _isLoadingToday = true;
        shouldShowLoading = true;
      }
      if (!_hasLoadedRecords) {
        _isLoadingRecords = true;
        shouldShowLoading = true;
      }
      if (!_hasLoadedStats) {
        _isLoadingStats = true;
        shouldShowLoading = true;
      }
      if (shouldShowLoading) {
        _safeNotify();
      }
    }

    await Future.wait([
      _fetchTodayRecords(),
      _fetchRecords(),
      _fetchStats(),
    ]);

    _safeNotify();
  }

  Future<void> loadTodayRecords() async {
    if (!_hasLoadedToday) {
      _isLoadingToday = true;
      _todayError = null;
      _safeNotify();
    }

    await _fetchTodayRecords();
    _safeNotify();
  }

  Future<void> loadRecords() async {
    if (!_hasLoadedRecords) {
      _isLoadingRecords = true;
      _recordsError = null;
      _safeNotify();
    }

    await _fetchRecords();
    _safeNotify();
  }

  Future<void> setSelectedDate(String? date) async {
    _selectedDate = date;
    await loadRecords();
  }

  Future<void> loadStats() async {
    if (!_hasLoadedStats) {
      _isLoadingStats = true;
      _statsError = null;
      _safeNotify();
    }

    await _fetchStats();
    _safeNotify();
  }

  Future<bool> deleteRecord(int id) async {
    try {
      await _databaseService.deleteRecord(id);
      await loadAll(silent: true);
      return true;
    } catch (error) {
      _recordsError = '删除记录失败，请稍后重试。';
      debugPrint('删除记录失败: $error');
      _safeNotify();
      return false;
    }
  }

  void clearTodayError() {
    _todayError = null;
    _safeNotify();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
