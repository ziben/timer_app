import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/timer_record.dart';
import '../services/database_service.dart';
import '../utils/time_formatter.dart';

@immutable
class DailyStatPoint {
  const DailyStatPoint({
    required this.date,
    required this.durationSeconds,
  });

  final String date;
  final int durationSeconds;
}

@immutable
class TagStatItem {
  const TagStatItem({
    required this.tag,
    required this.durationSeconds,
    required this.percentage,
  });

  final String tag;
  final int durationSeconds;
  final double percentage;
}

@immutable
class ImportBackupResult {
  const ImportBackupResult({
    required this.importedCount,
    required this.duplicateCount,
    required this.skippedCount,
    this.errorMessage,
  });

  final int importedCount;
  final int duplicateCount;
  final int skippedCount;
  final String? errorMessage;

  bool get hasError => errorMessage != null;
}

/// 统一管理计时记录与统计状态，单次 SQLite 查询 + 单趟 O(N) 派生缓存。
class RecordsProvider extends ChangeNotifier {
  RecordsProvider({DatabaseService? databaseService})
      : _databaseService = databaseService ?? DatabaseService.instance;

  static const _prefDailyGoalMinutes = 'app_daily_goal_minutes';

  final DatabaseService _databaseService;
  bool _disposed = false;
  Future<void> _prefsQueue = Future.value();

  int _dailyGoalMinutes = 60;
  bool _hasLoadedGoal = false;

  List<TimerRecord> _todayRecords = const [];
  int _todayTotalDuration = 0;
  bool _isLoadingToday = false;
  bool _hasLoadedToday = false;
  String? _todayError;

  List<TimerRecord> _allRecordsCache = const [];
  List<TimerRecord> _records = const [];
  Map<String, List<TimerRecord>> _groupedRecords = const {};
  List<String> _sortedGroupDates = const [];
  List<String> _availableFilterTags = const [];
  bool _isLoadingRecords = false;
  bool _hasLoadedRecords = false;
  String? _recordsError;
  String? _selectedDate;
  String? _selectedTag;

  Map<String, int> _dailyStats = const {};
  List<MapEntry<String, int>> _dailyStatsEntries = const [];
  List<DailyStatPoint> _last7DaysStats = const [];
  List<TagStatItem> _tagStats = const [];
  int _currentStreakDays = 0;
  bool _isLoadingStats = false;
  bool _hasLoadedStats = false;
  String? _statsError;

  List<TimerRecord> get todayRecords => _todayRecords;
  bool get isLoadingToday => _isLoadingToday;
  String? get todayError => _todayError;

  int get todayTotalDuration => _todayTotalDuration;

  int get dailyGoalMinutes => _dailyGoalMinutes;
  int get dailyGoalSeconds => _dailyGoalMinutes * 60;

  double get todayGoalProgress => _dailyGoalMinutes <= 0
      ? 0.0
      : (_todayTotalDuration / dailyGoalSeconds).clamp(0.0, 1.0);

  bool get isTodayGoalReached =>
      _dailyGoalMinutes > 0 && _todayTotalDuration >= dailyGoalSeconds;

  List<TimerRecord> get records => _records;
  int get totalRecordsCount => _allRecordsCache.length;
  Map<String, List<TimerRecord>> get groupedRecords => _groupedRecords;
  List<String> get sortedGroupDates => _sortedGroupDates;
  bool get isLoadingRecords => _isLoadingRecords;
  String? get recordsError => _recordsError;
  String? get selectedDate => _selectedDate;
  String? get selectedTag => _selectedTag;

  List<String> get availableFilterTags => _availableFilterTags;

  Map<String, int> get dailyStats => _dailyStats;
  List<MapEntry<String, int>> get dailyStatsEntries => _dailyStatsEntries;
  bool get isLoadingStats => _isLoadingStats;
  String? get statsError => _statsError;

  List<DailyStatPoint> get last7DaysStats => _last7DaysStats;
  List<TagStatItem> get tagStats => _tagStats;
  int get currentStreakDays => _currentStreakDays;

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  void _applyRecordFilters() {
    final filtered = <TimerRecord>[];
    final grouped = <String, List<TimerRecord>>{};

    for (final record in _allRecordsCache) {
      if (_selectedDate != null && record.date != _selectedDate) {
        continue;
      }
      if (_selectedTag != null) {
        final tags = record.tags;
        if (tags == null || !tags.contains(_selectedTag)) {
          continue;
        }
      }
      filtered.add(record);
      grouped.putIfAbsent(record.date, () => []).add(record);
    }

    _records = List<TimerRecord>.unmodifiable(filtered);
    _groupedRecords = Map<String, List<TimerRecord>>.unmodifiable({
      for (final entry in grouped.entries)
        entry.key: List<TimerRecord>.unmodifiable(entry.value),
    });
    final dates = grouped.keys.toList()..sort((a, b) => b.compareTo(a));
    _sortedGroupDates = List<String>.unmodifiable(dates);
  }

  void _rebuildDerivedState() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final todayStr = TimeFormatter.formatDate(today);

    final todayList = <TimerRecord>[];
    var todayDuration = 0;
    final dailyTotals = <String, int>{};
    final filterTagsSet = <String>{};
    final tagTotals = <String, int>{};

    final filtered = <TimerRecord>[];
    final grouped = <String, List<TimerRecord>>{};

    for (final record in _allRecordsCache) {
      if (record.date == todayStr) {
        todayList.add(record);
        todayDuration += record.duration;
      }

      dailyTotals[record.date] =
          (dailyTotals[record.date] ?? 0) + record.duration;

      final tags = record.tags;
      if (tags == null || tags.isEmpty) {
        tagTotals['未分类'] = (tagTotals['未分类'] ?? 0) + record.duration;
      } else {
        for (final tag in tags) {
          final trimmed = tag.trim();
          if (trimmed.isNotEmpty) {
            filterTagsSet.add(tag);
            tagTotals[tag] = (tagTotals[tag] ?? 0) + record.duration;
          } else {
            tagTotals['未分类'] = (tagTotals['未分类'] ?? 0) + record.duration;
          }
        }
      }

      final matchesDate = _selectedDate == null || record.date == _selectedDate;
      final matchesTag =
          _selectedTag == null || (tags != null && tags.contains(_selectedTag));
      if (matchesDate && matchesTag) {
        filtered.add(record);
        grouped.putIfAbsent(record.date, () => []).add(record);
      }
    }

    _todayRecords = List<TimerRecord>.unmodifiable(todayList);
    _todayTotalDuration = todayDuration;
    _availableFilterTags = List<String>.unmodifiable(filterTagsSet);

    _records = List<TimerRecord>.unmodifiable(filtered);
    _groupedRecords = Map<String, List<TimerRecord>>.unmodifiable({
      for (final entry in grouped.entries)
        entry.key: List<TimerRecord>.unmodifiable(entry.value),
    });
    final sortedDates = grouped.keys.toList()..sort((a, b) => b.compareTo(a));
    _sortedGroupDates = List<String>.unmodifiable(sortedDates);

    _dailyStats = Map<String, int>.unmodifiable(dailyTotals);
    final dailyEntries = dailyTotals.entries.toList()
      ..sort((a, b) => b.key.compareTo(a.key));
    _dailyStatsEntries =
        List<MapEntry<String, int>>.unmodifiable(dailyEntries);

    if (tagTotals.isEmpty) {
      _tagStats = const [];
    } else {
      final grandTotal = tagTotals.values.fold<int>(0, (sum, v) => sum + v);
      final sortedTagEntries = tagTotals.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      _tagStats = List<TagStatItem>.unmodifiable(
        sortedTagEntries.map(
          (entry) => TagStatItem(
            tag: entry.key,
            durationSeconds: entry.value,
            percentage: grandTotal > 0 ? entry.value / grandTotal : 0.0,
          ),
        ),
      );
    }

    final points = <DailyStatPoint>[];
    for (var offset = 6; offset >= 0; offset--) {
      final day = today.subtract(Duration(days: offset));
      final dateStr = TimeFormatter.formatDate(day);
      points.add(
        DailyStatPoint(
          date: dateStr,
          durationSeconds: dailyTotals[dateStr] ?? 0,
        ),
      );
    }
    _last7DaysStats = List<DailyStatPoint>.unmodifiable(points);

    if (dailyTotals.isEmpty) {
      _currentStreakDays = 0;
    } else {
      var cursor = dailyTotals.containsKey(todayStr)
          ? today
          : today.subtract(const Duration(days: 1));
      var streak = 0;
      while (true) {
        final key = TimeFormatter.formatDate(cursor);
        if (!dailyTotals.containsKey(key)) break;
        streak++;
        cursor = cursor.subtract(const Duration(days: 1));
      }
      _currentStreakDays = streak;
    }
  }

  Future<void> _fetchAllAndDerive() async {
    try {
      final records = await _databaseService.getAllRecords();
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

  Future<void> _fetchGoalPreference() async {
    try {
      await _prefsQueue;
      final prefs = await SharedPreferences.getInstance();
      if (_disposed) return;
      final saved = prefs.getInt(_prefDailyGoalMinutes);
      if (saved != null && saved >= 0) {
        _dailyGoalMinutes = saved;
      }
      _hasLoadedGoal = true;
    } catch (e) {
      debugPrint('加载每日目标偏好失败: $e');
    }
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
    _prefsQueue = _prefsQueue.then((_) async {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setInt(_prefDailyGoalMinutes, minutes);
      } catch (e) {
        debugPrint('保存每日目标偏好失败: $e');
      }
    });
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
      await _databaseService.insertRecord(record);
      await loadAll(silent: true);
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
    _selectedDate = date;
    if (!_hasLoadedRecords) {
      await loadRecords();
      return;
    }
    _applyRecordFilters();
    _safeNotify();
  }

  Future<void> setSelectedTag(String? tag) async {
    _selectedTag = tag;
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
      await _databaseService.updateRecordTags(id, tags);
      await loadAll(silent: true);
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

  Future<bool> restoreRecord(TimerRecord record) async {
    try {
      await _databaseService.restoreRecord(record);
      await loadAll(silent: true);
      return true;
    } catch (error) {
      _recordsError = '恢复记录失败，请稍后重试。';
      debugPrint('恢复记录失败: $error');
      _safeNotify();
      return false;
    }
  }

  String exportRecordsAsJson() {
    final payload = {
      'exportedAt': DateTime.now().toIso8601String(),
      'totalCount': _allRecordsCache.length,
      'records': _allRecordsCache
          .map(
            (record) => {
              'id': record.id,
              'date': record.date,
              'startTime': record.startTime.toIso8601String(),
              'endTime': record.endTime?.toIso8601String(),
              'duration': record.duration,
              'tags': record.tags ?? <String>[],
            },
          )
          .toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  DateTime? _parseImportDateTime(dynamic raw) {
    if (raw is String) {
      return DateTime.tryParse(raw);
    }
    if (raw is int) {
      return DateTime.fromMillisecondsSinceEpoch(raw);
    }
    return null;
  }

  List<String>? _parseImportTags(dynamic raw) {
    if (raw is List) {
      final list = raw
          .map((item) => item.toString().trim())
          .where((item) => item.isNotEmpty)
          .toList();
      return list.isEmpty ? null : list;
    }
    if (raw is String && raw.trim().isNotEmpty) {
      final list = raw
          .split(',')
          .map((item) => item.trim())
          .where((item) => item.isNotEmpty)
          .toList();
      return list.isEmpty ? null : list;
    }
    return null;
  }

  Future<ImportBackupResult> importRecordsFromJson(String rawJson) async {
    final trimmed = rawJson.trim();
    if (trimmed.isEmpty) {
      return const ImportBackupResult(
        importedCount: 0,
        duplicateCount: 0,
        skippedCount: 0,
        errorMessage: '请先粘贴 JSON 备份内容',
      );
    }

    dynamic decoded;
    try {
      decoded = jsonDecode(trimmed);
    } on FormatException {
      return const ImportBackupResult(
        importedCount: 0,
        duplicateCount: 0,
        skippedCount: 0,
        errorMessage: 'JSON 格式无效，请检查备份内容',
      );
    }

    final List<dynamic>? rawRecords;
    if (decoded is Map && decoded['records'] is List) {
      rawRecords = decoded['records'] as List<dynamic>;
    } else if (decoded is List) {
      rawRecords = decoded;
    } else {
      return const ImportBackupResult(
        importedCount: 0,
        duplicateCount: 0,
        skippedCount: 0,
        errorMessage: '未找到有效的 records 记录列表',
      );
    }

    if (!_hasLoadedRecords) {
      await _fetchAllAndDerive();
    }

    final existingKeys = _allRecordsCache
        .map((r) => '${r.startTime.millisecondsSinceEpoch}_${r.duration}_${r.date}')
        .toSet();

    final toInsert = <TimerRecord>[];
    var duplicateCount = 0;
    var skippedCount = 0;

    for (final item in rawRecords) {
      if (item is! Map) {
        skippedCount++;
        continue;
      }

      final startTime = _parseImportDateTime(item['startTime']);
      final rawDuration = item['duration'];
      if (startTime == null || rawDuration is! int || rawDuration <= 0) {
        skippedCount++;
        continue;
      }

      final endTime = _parseImportDateTime(item['endTime']);
      final rawDate = item['date'];
      final date = (rawDate is String && rawDate.trim().isNotEmpty)
          ? rawDate.trim()
          : TimeFormatter.formatDate(startTime);
      final tags = _parseImportTags(item['tags']);

      final signature =
          '${startTime.millisecondsSinceEpoch}_${rawDuration}_$date';
      if (!existingKeys.add(signature)) {
        duplicateCount++;
        continue;
      }

      toInsert.add(
        TimerRecord(
          startTime: startTime,
          endTime: endTime,
          duration: rawDuration,
          tags: tags,
          date: date,
        ),
      );
    }

    if (toInsert.isNotEmpty) {
      await _databaseService.insertRecordsBatch(toInsert);
      await loadAll(silent: true);
    }

    return ImportBackupResult(
      importedCount: toInsert.length,
      duplicateCount: duplicateCount,
      skippedCount: skippedCount,
    );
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
