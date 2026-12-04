import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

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

  List<TimerRecord> _allRecordsCache = [];
  List<TimerRecord> _records = [];
  Map<String, List<TimerRecord>> _groupedRecords = {};
  bool _isLoadingRecords = false;
  bool _hasLoadedRecords = false;
  String? _recordsError;
  String? _selectedDate;
  String? _selectedTag;

  Map<String, int> _dailyStats = {};
  bool _isLoadingStats = false;
  bool _hasLoadedStats = false;
  String? _statsError;

  List<TimerRecord> get todayRecords => List.unmodifiable(_todayRecords);
  bool get isLoadingToday => _isLoadingToday;
  String? get todayError => _todayError;

  int get todayTotalDuration =>
      _todayRecords.fold(0, (sum, record) => sum + record.duration);

  List<TimerRecord> get records => List.unmodifiable(_records);
  Map<String, List<TimerRecord>> get groupedRecords =>
      Map.unmodifiable(_groupedRecords);
  bool get isLoadingRecords => _isLoadingRecords;
  String? get recordsError => _recordsError;
  String? get selectedDate => _selectedDate;
  String? get selectedTag => _selectedTag;

  List<String> get availableFilterTags {
    final seen = <String>{};
    for (final record in _allRecordsCache) {
      final tags = record.tags;
      if (tags == null) continue;
      for (final tag in tags) {
        if (tag.trim().isNotEmpty) {
          seen.add(tag);
        }
      }
    }
    return seen.toList();
  }

  Map<String, int> get dailyStats => Map.unmodifiable(_dailyStats);
  bool get isLoadingStats => _isLoadingStats;
  String? get statsError => _statsError;

  List<DailyStatPoint> get last7DaysStats {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final points = <DailyStatPoint>[];
    for (var offset = 6; offset >= 0; offset--) {
      final day = today.subtract(Duration(days: offset));
      final dateStr = DateFormat('yyyy-MM-dd').format(day);
      points.add(
        DailyStatPoint(
          date: dateStr,
          durationSeconds: _dailyStats[dateStr] ?? 0,
        ),
      );
    }
    return points;
  }

  List<TagStatItem> get tagStats {
    if (_allRecordsCache.isEmpty) return const [];
    final totals = <String, int>{};
    for (final record in _allRecordsCache) {
      final tags = record.tags;
      if (tags == null || tags.isEmpty) {
        totals['未分类'] = (totals['未分类'] ?? 0) + record.duration;
      } else {
        for (final tag in tags) {
          final key = tag.trim().isEmpty ? '未分类' : tag;
          totals[key] = (totals[key] ?? 0) + record.duration;
        }
      }
    }
    final grandTotal = totals.values.fold<int>(0, (sum, v) => sum + v);
    final entries = totals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return entries
        .map(
          (entry) => TagStatItem(
            tag: entry.key,
            durationSeconds: entry.value,
            percentage: grandTotal > 0 ? entry.value / grandTotal : 0.0,
          ),
        )
        .toList();
  }

  int get currentStreakDays {
    if (_dailyStats.isEmpty) return 0;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final todayStr = DateFormat('yyyy-MM-dd').format(today);
    var cursor = _dailyStats.containsKey(todayStr)
        ? today
        : today.subtract(const Duration(days: 1));
    var streak = 0;
    while (true) {
      final key = DateFormat('yyyy-MM-dd').format(cursor);
      if (!_dailyStats.containsKey(key)) break;
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  void _applyRecordFilters() {
    final filtered = _allRecordsCache.where((record) {
      if (_selectedDate != null && record.date != _selectedDate) {
        return false;
      }
      if (_selectedTag != null) {
        final tags = record.tags;
        if (tags == null || !tags.contains(_selectedTag)) {
          return false;
        }
      }
      return true;
    }).toList();

    final grouped = <String, List<TimerRecord>>{};
    for (final record in filtered) {
      grouped.putIfAbsent(record.date, () => []).add(record);
    }

    _records = filtered;
    _groupedRecords = grouped;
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
      _allRecordsCache = await _databaseService.getAllRecords();
      _applyRecordFilters();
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
    if (_hasLoadedRecords) {
      _applyRecordFilters();
      _safeNotify();
    }
    await loadRecords();
  }

  Future<void> setSelectedTag(String? tag) async {
    _selectedTag = tag;
    if (_hasLoadedRecords) {
      _applyRecordFilters();
      _safeNotify();
    }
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
      await _fetchRecords();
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
