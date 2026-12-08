import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/repositories/preferences_repository.dart';
import '../data/repositories/timer_record_repository.dart';
import '../domain/entities/focus_insights.dart';
import '../domain/services/backup_codec.dart';
import '../domain/services/records_aggregator.dart';
import '../models/timer_record.dart';
import '../services/database_service.dart';
import '../utils/time_formatter.dart';

export '../domain/entities/focus_insights.dart'
    show
        DailyStatPoint,
        HeatmapCell,
        ImportBackupResult,
        RecordsDateHeaderItem,
        RecordsEntryItem,
        RecordsListItem,
        TagStatItem,
        WeeklyComparison;

/// 统一管理计时记录与统计状态：
/// - 首次单次 SQLite 查询 + 单趟 O(N) 派生快照
/// - 新增 / 删除 / 恢复 / 更新标签走 O(1)/O(logN) 增量缓存同步，零全表重读
class RecordsProvider extends ChangeNotifier {
  RecordsProvider({
    DatabaseService? databaseService,
    TimerRecordRepository? repository,
    PreferencesRepository? preferencesRepository,
  })  : _repository =
            repository ?? SqliteTimerRecordRepository(databaseService),
        _prefsRepo = preferencesRepository ?? PreferencesRepository();

  static const _prefDailyGoalMinutes = 'app_daily_goal_minutes';

  final TimerRecordRepository _repository;
  final PreferencesRepository _prefsRepo;
  bool _disposed = false;

  int _dailyGoalMinutes = 60;
  bool _hasLoadedGoal = false;

  List<TimerRecord> _allRecordsCache = const [];
  RecordsSnapshot _snapshot = RecordsSnapshot.empty;

  bool _isLoadingToday = false;
  bool _hasLoadedToday = false;
  String? _todayError;

  bool _isLoadingRecords = false;
  bool _hasLoadedRecords = false;
  String? _recordsError;
  String? _selectedDate;
  String? _selectedTag;
  String _searchQuery = '';

  bool _isLoadingStats = false;
  bool _hasLoadedStats = false;
  String? _statsError;

  List<TimerRecord> get todayRecords => _snapshot.todayRecords;
  bool get isLoadingToday => _isLoadingToday;
  String? get todayError => _todayError;

  int get todayTotalDuration => _snapshot.todayTotalDuration;
  int get totalDurationSeconds => _snapshot.totalDurationSeconds;
  int get averageDailySeconds => _snapshot.averageDailySeconds;
  MapEntry<String, int>? get bestDayEntry => _snapshot.bestDayEntry;

  int get dailyGoalMinutes => _dailyGoalMinutes;
  int get dailyGoalSeconds => _dailyGoalMinutes * 60;

  double get todayGoalProgress => _dailyGoalMinutes <= 0
      ? 0.0
      : (_snapshot.todayTotalDuration / dailyGoalSeconds).clamp(0.0, 1.0);

  bool get isTodayGoalReached =>
      _dailyGoalMinutes > 0 && _snapshot.todayTotalDuration >= dailyGoalSeconds;

  List<TimerRecord> get records => _snapshot.filteredRecords;
  int get totalRecordsCount => _allRecordsCache.length;
  Map<String, List<TimerRecord>> get groupedRecords =>
      _snapshot.groupedRecords;
  List<String> get sortedGroupDates => _snapshot.sortedGroupDates;
  bool get isLoadingRecords => _isLoadingRecords;
  String? get recordsError => _recordsError;
  String? get selectedDate => _selectedDate;
  String? get selectedTag => _selectedTag;
  String get searchQuery => _searchQuery;

  List<String> get availableFilterTags => _snapshot.availableFilterTags;

  Map<String, int> get dailyStats => _snapshot.dailyStats;
  List<MapEntry<String, int>> get dailyStatsEntries =>
      _snapshot.dailyStatsEntries;
  bool get isLoadingStats => _isLoadingStats;
  String? get statsError => _statsError;

  List<DailyStatPoint> get last7DaysStats => _snapshot.last7DaysStats;
  WeeklyComparison get weeklyComparison => _snapshot.weeklyComparison;
  List<HeatmapCell> get heatmapCells => _snapshot.heatmapCells;
  List<TagStatItem> get tagStats => _snapshot.tagStats;
  int get currentStreakDays => _snapshot.currentStreakDays;
  int get longestStreakDays => _snapshot.longestStreakDays;

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  void _applyRecordFilters() {
    final filtered = RecordsAggregator.applyFilters(
      _allRecordsCache,
      selectedDate: _selectedDate,
      selectedTag: _selectedTag,
      searchQuery: _searchQuery,
    );
    _snapshot = _snapshot.copyWithFilters(
      filteredRecords: filtered.filteredRecords,
      groupedRecords: filtered.groupedRecords,
      sortedGroupDates: filtered.sortedGroupDates,
    );
  }

  void _rebuildDerivedState() {
    _snapshot = RecordsAggregator.build(
      _allRecordsCache,
      selectedDate: _selectedDate,
      selectedTag: _selectedTag,
      searchQuery: _searchQuery,
    );
  }

  Future<void> _fetchAllAndDerive() async {
    try {
      final records = await _repository.getAllRecords();
      if (_disposed) return;
      _allRecordsCache = records;
      _rebuildDerivedState();
      _todayError = null;
      _recordsError = null;
      _statsError = null;
    } catch (error) {
      _todayError = '今天的记录加载失败，请稍后重试。';
      _recordsError = '记录加载失败，请稍后重试。';
      _statsError = '统计数据加载失败，请稍后重试。';
      debugPrint('加载记录失败: $error');
    } finally {
      _hasLoadedToday = true;
      _hasLoadedRecords = true;
      _hasLoadedStats = true;
      _isLoadingToday = false;
      _isLoadingRecords = false;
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
      _fetchAllAndDerive(),
      if (!_hasLoadedGoal) _fetchGoalPreference(),
    ]);

    _safeNotify();
  }

  /// 增量吸收一条刚写入数据库的计时记录，零 SQLite 全表重查。
  void ingestSavedRecord(TimerRecord record) {
    if (_disposed) return;
    if (!_hasLoadedRecords) {
      unawaited(loadAll(silent: true));
      return;
    }
    _allRecordsCache = RecordsAggregator.insertIntoSortedCache(
      _allRecordsCache,
      record,
    );
    _rebuildDerivedState();
    _safeNotify();
  }

  Future<void> _fetchGoalPreference() async {
    final saved = await _prefsRepo.read(
      (prefs) => prefs.getInt(_prefDailyGoalMinutes),
      debugContext: '加载每日目标偏好',
    );
    if (_disposed) return;
    if (saved != null && saved >= 0) {
      _dailyGoalMinutes = saved;
    }
    _hasLoadedGoal = true;
  }

  Future<void> loadGoalPreference() async {
    await _fetchGoalPreference();
    _safeNotify();
  }

  void setDailyGoalMinutes(int minutes) {
    if (minutes < 0) return;
    _dailyGoalMinutes = minutes;
    _hasLoadedGoal = true;
    _safeNotify();
    unawaited(
      _prefsRepo.enqueueWrite(
        (prefs) => prefs.setInt(_prefDailyGoalMinutes, minutes),
        debugContext: '保存每日目标偏好',
      ),
    );
  }

  Future<bool> addManualRecord({
    required DateTime startTime,
    required int durationSeconds,
    List<String>? tags,
  }) async {
    if (durationSeconds <= 0) return false;
    final cleanedList = tags
        ?.map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toList();
    final cleanedTags =
        (cleanedList == null || cleanedList.isEmpty) ? null : cleanedList;

    final record = TimerRecord(
      startTime: startTime,
      endTime: startTime.add(Duration(seconds: durationSeconds)),
      duration: durationSeconds,
      tags: cleanedTags,
      date: TimeFormatter.formatDate(startTime),
    );

    try {
      final id = await _repository.insertRecord(record);
      if (_disposed) return true;
      final saved = TimerRecord(
        id: id,
        startTime: record.startTime,
        endTime: record.endTime,
        duration: record.duration,
        tags: record.tags,
        date: record.date,
      );
      if (_hasLoadedRecords) {
        _allRecordsCache = RecordsAggregator.insertIntoSortedCache(
          _allRecordsCache,
          saved,
        );
        _rebuildDerivedState();
        _safeNotify();
      } else {
        await loadAll(silent: true);
      }
      return true;
    } catch (error) {
      _recordsError = '补录记录失败，请稍后重试。';
      debugPrint('补录记录失败: $error');
      _safeNotify();
      return false;
    }
  }

  Future<void> loadTodayRecords() async {
    if (!_hasLoadedToday) {
      _isLoadingToday = true;
      _todayError = null;
      _safeNotify();
    }

    await _fetchAllAndDerive();
    _safeNotify();
  }

  Future<void> loadRecords() async {
    if (!_hasLoadedRecords) {
      _isLoadingRecords = true;
      _recordsError = null;
      _safeNotify();
    }

    await _fetchAllAndDerive();
    _safeNotify();
  }

  Future<void> setSelectedDate(String? date) async {
    if (_selectedDate == date && _hasLoadedRecords) return;
    _selectedDate = date;
    if (!_hasLoadedRecords) {
      await loadRecords();
      return;
    }
    _applyRecordFilters();
    _safeNotify();
  }

  Future<void> setSelectedTag(String? tag) async {
    if (_selectedTag == tag && _hasLoadedRecords) return;
    _selectedTag = tag;
    if (!_hasLoadedRecords) {
      await loadRecords();
      return;
    }
    _applyRecordFilters();
    _safeNotify();
  }

  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    if (!_hasLoadedRecords) {
      unawaited(loadRecords());
      return;
    }
    _applyRecordFilters();
    _safeNotify();
  }

  Future<void> applyFilters({
    String? date,
    String? tag,
    String? query,
  }) async {
    _selectedDate = date;
    _selectedTag = tag;
    if (query != null) {
      _searchQuery = query;
    }
    if (!_hasLoadedRecords) {
      await loadRecords();
      return;
    }
    _applyRecordFilters();
    _safeNotify();
  }

  Future<void> loadStats() async {
    if (!_hasLoadedStats) {
      _isLoadingStats = true;
      _statsError = null;
      _safeNotify();
    }

    await _fetchAllAndDerive();
    _safeNotify();
  }

  Future<bool> updateRecordTags(int id, List<String> tags) async {
    try {
      await _repository.updateRecordTags(id, tags);
      if (_disposed) return true;
      if (_hasLoadedRecords) {
        _allRecordsCache = RecordsAggregator.updateTagsInCache(
          _allRecordsCache,
          id,
          tags,
        );
        _rebuildDerivedState();
        _safeNotify();
      } else {
        await loadAll(silent: true);
      }
      return true;
    } catch (error) {
      _recordsError = '更新标签失败，请稍后重试。';
      debugPrint('更新标签失败: $error');
      _safeNotify();
      return false;
    }
  }

  Future<bool> deleteRecord(int id) async {
    try {
      await _repository.deleteRecord(id);
      if (_disposed) return true;
      if (_hasLoadedRecords) {
        _allRecordsCache = RecordsAggregator.removeFromCache(
          _allRecordsCache,
          id,
        );
        _rebuildDerivedState();
        _safeNotify();
      } else {
        await loadAll(silent: true);
      }
      return true;
    } catch (error) {
      _recordsError = '删除记录失败，请稍后重试。';
      debugPrint('删除记录失败: $error');
      _safeNotify();
      return false;
    }
  }

  Future<bool> restoreRecord(TimerRecord record) async {
    try {
      final restoredId = await _repository.restoreRecord(record);
      if (_disposed) return true;
      final effective = TimerRecord(
        id: record.id ?? restoredId,
        startTime: record.startTime,
        endTime: record.endTime,
        duration: record.duration,
        tags: record.tags,
        date: record.date,
      );
      if (_hasLoadedRecords) {
        _allRecordsCache = RecordsAggregator.insertIntoSortedCache(
          _allRecordsCache,
          effective,
        );
        _rebuildDerivedState();
        _safeNotify();
      } else {
        await loadAll(silent: true);
      }
      return true;
    } catch (error) {
      _recordsError = '恢复记录失败，请稍后重试。';
      debugPrint('恢复记录失败: $error');
      _safeNotify();
      return false;
    }
  }

  String exportRecordsAsJson() {
    return BackupCodec.encodeSync(_allRecordsCache);
  }

  Future<String> exportRecordsAsJsonAsync() {
    return BackupCodec.encodeAsync(_allRecordsCache);
  }

  Future<ImportBackupResult> importRecordsFromJson(String rawJson) async {
    if (!_hasLoadedRecords) {
      await _fetchAllAndDerive();
    }

    final parsed = await BackupCodec.parseAndDeduplicate(
      rawJson,
      _allRecordsCache,
    );
    if (parsed.summary.hasError) {
      return parsed.summary;
    }

    if (parsed.toInsert.isNotEmpty) {
      await _repository.insertRecordsBatch(parsed.toInsert);
      await loadAll(silent: true);
    }

    return parsed.summary;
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
