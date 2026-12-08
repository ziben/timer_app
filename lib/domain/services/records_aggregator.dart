import 'package:flutter/foundation.dart';

import '../../models/timer_record.dart';
import '../../utils/time_formatter.dart';
import '../entities/focus_insights.dart';

@immutable
class RecordsSnapshot {
  const RecordsSnapshot({
    required this.todayRecords,
    required this.todayTotalDuration,
    required this.totalDurationSeconds,
    required this.averageDailySeconds,
    required this.bestDayEntry,
    required this.dailyStats,
    required this.dailyStatsEntries,
    required this.last7DaysStats,
    required this.weeklyComparison,
    required this.heatmapCells,
    required this.tagStats,
    required this.availableFilterTags,
    required this.currentStreakDays,
    required this.longestStreakDays,
    required this.filteredRecords,
    required this.groupedRecords,
    required this.sortedGroupDates,
  });

  static const empty = RecordsSnapshot(
    todayRecords: [],
    todayTotalDuration: 0,
    totalDurationSeconds: 0,
    averageDailySeconds: 0,
    bestDayEntry: null,
    dailyStats: {},
    dailyStatsEntries: [],
    last7DaysStats: [],
    weeklyComparison: WeeklyComparison(
      thisWeekSeconds: 0,
      prevWeekSeconds: 0,
      deltaRatio: null,
    ),
    heatmapCells: [],
    tagStats: [],
    availableFilterTags: [],
    currentStreakDays: 0,
    longestStreakDays: 0,
    filteredRecords: [],
    groupedRecords: {},
    sortedGroupDates: [],
  );

  final List<TimerRecord> todayRecords;
  final int todayTotalDuration;
  final int totalDurationSeconds;
  final int averageDailySeconds;
  final MapEntry<String, int>? bestDayEntry;
  final Map<String, int> dailyStats;
  final List<MapEntry<String, int>> dailyStatsEntries;
  final List<DailyStatPoint> last7DaysStats;
  final WeeklyComparison weeklyComparison;
  final List<HeatmapCell> heatmapCells;
  final List<TagStatItem> tagStats;
  final List<String> availableFilterTags;
  final int currentStreakDays;
  final int longestStreakDays;
  final List<TimerRecord> filteredRecords;
  final Map<String, List<TimerRecord>> groupedRecords;
  final List<String> sortedGroupDates;

  RecordsSnapshot copyWithFilters({
    required List<TimerRecord> filteredRecords,
    required Map<String, List<TimerRecord>> groupedRecords,
    required List<String> sortedGroupDates,
  }) {
    return RecordsSnapshot(
      todayRecords: todayRecords,
      todayTotalDuration: todayTotalDuration,
      totalDurationSeconds: totalDurationSeconds,
      averageDailySeconds: averageDailySeconds,
      bestDayEntry: bestDayEntry,
      dailyStats: dailyStats,
      dailyStatsEntries: dailyStatsEntries,
      last7DaysStats: last7DaysStats,
      weeklyComparison: weeklyComparison,
      heatmapCells: heatmapCells,
      tagStats: tagStats,
      availableFilterTags: availableFilterTags,
      currentStreakDays: currentStreakDays,
      longestStreakDays: longestStreakDays,
      filteredRecords: filteredRecords,
      groupedRecords: groupedRecords,
      sortedGroupDates: sortedGroupDates,
    );
  }
}

/// 纯领域聚合引擎：单趟 O(N) 构建全部统计与筛选缓存，同时提供 O(1)/O(logN) 增量缓存维护。
class RecordsAggregator {
  const RecordsAggregator._();

  static RecordsSnapshot build(
    List<TimerRecord> allRecords, {
    DateTime? now,
    String? selectedDate,
    String? selectedTag,
    String searchQuery = '',
  }) {
    final current = now ?? DateTime.now();
    final today = DateTime(current.year, current.month, current.day);
    final todayStr = TimeFormatter.formatDate(today);
    final normalizedQuery = searchQuery.trim().toLowerCase();

    final todayList = <TimerRecord>[];
    var todayDuration = 0;
    var totalDuration = 0;
    final dailyTotals = <String, int>{};
    final filterTagsSet = <String>{};
    final tagTotals = <String, int>{};

    final filtered = <TimerRecord>[];
    final grouped = <String, List<TimerRecord>>{};

    for (final record in allRecords) {
      totalDuration += record.duration;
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

      if (_matchesFilter(record, selectedDate, selectedTag, normalizedQuery)) {
        filtered.add(record);
        grouped.putIfAbsent(record.date, () => []).add(record);
      }
    }

    final sortedGroupDates = grouped.keys.toList()
      ..sort((a, b) => b.compareTo(a));

    final dailyEntries = dailyTotals.entries.toList()
      ..sort((a, b) => b.key.compareTo(a.key));

    MapEntry<String, int>? bestDay;
    for (final entry in dailyEntries) {
      if (bestDay == null || entry.value > bestDay.value) {
        bestDay = entry;
      }
    }

    final averageDailySeconds =
        dailyTotals.isEmpty ? 0 : (totalDuration / dailyTotals.length).round();

    final List<TagStatItem> tagStats;
    if (tagTotals.isEmpty) {
      tagStats = const [];
    } else {
      final grandTotal = tagTotals.values.fold<int>(0, (sum, v) => sum + v);
      final sortedTagEntries = tagTotals.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      tagStats = List<TagStatItem>.unmodifiable(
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
    var thisWeekSeconds = 0;
    for (var offset = 6; offset >= 0; offset--) {
      final day = today.subtract(Duration(days: offset));
      final dateStr = TimeFormatter.formatDate(day);
      final secs = dailyTotals[dateStr] ?? 0;
      thisWeekSeconds += secs;
      points.add(DailyStatPoint(date: dateStr, durationSeconds: secs));
    }

    var prevWeekSeconds = 0;
    for (var offset = 13; offset >= 7; offset--) {
      final day = today.subtract(Duration(days: offset));
      final dateStr = TimeFormatter.formatDate(day);
      prevWeekSeconds += dailyTotals[dateStr] ?? 0;
    }

    final double? deltaRatio = prevWeekSeconds > 0
        ? (thisWeekSeconds - prevWeekSeconds) / prevWeekSeconds
        : null;

    final heatmap = _buildHeatmap84Days(today, dailyTotals);
    final streaks = _computeStreaks(today, todayStr, dailyTotals);

    return RecordsSnapshot(
      todayRecords: List<TimerRecord>.unmodifiable(todayList),
      todayTotalDuration: todayDuration,
      totalDurationSeconds: totalDuration,
      averageDailySeconds: averageDailySeconds,
      bestDayEntry: bestDay,
      dailyStats: Map<String, int>.unmodifiable(dailyTotals),
      dailyStatsEntries: List<MapEntry<String, int>>.unmodifiable(dailyEntries),
      last7DaysStats: List<DailyStatPoint>.unmodifiable(points),
      weeklyComparison: WeeklyComparison(
        thisWeekSeconds: thisWeekSeconds,
        prevWeekSeconds: prevWeekSeconds,
        deltaRatio: deltaRatio,
      ),
      heatmapCells: heatmap,
      tagStats: tagStats,
      availableFilterTags: List<String>.unmodifiable(filterTagsSet),
      currentStreakDays: streaks.current,
      longestStreakDays: streaks.longest,
      filteredRecords: List<TimerRecord>.unmodifiable(filtered),
      groupedRecords: Map<String, List<TimerRecord>>.unmodifiable({
        for (final entry in grouped.entries)
          entry.key: List<TimerRecord>.unmodifiable(entry.value),
      }),
      sortedGroupDates: List<String>.unmodifiable(sortedGroupDates),
    );
  }

  static ({
    List<TimerRecord> filteredRecords,
    Map<String, List<TimerRecord>> groupedRecords,
    List<String> sortedGroupDates,
  }) applyFilters(
    List<TimerRecord> allRecords, {
    String? selectedDate,
    String? selectedTag,
    String searchQuery = '',
  }) {
    final normalizedQuery = searchQuery.trim().toLowerCase();
    final filtered = <TimerRecord>[];
    final grouped = <String, List<TimerRecord>>{};

    for (final record in allRecords) {
      if (_matchesFilter(record, selectedDate, selectedTag, normalizedQuery)) {
        filtered.add(record);
        grouped.putIfAbsent(record.date, () => []).add(record);
      }
    }

    final sortedDates = grouped.keys.toList()..sort((a, b) => b.compareTo(a));
    return (
      filteredRecords: List<TimerRecord>.unmodifiable(filtered),
      groupedRecords: Map<String, List<TimerRecord>>.unmodifiable({
        for (final entry in grouped.entries)
          entry.key: List<TimerRecord>.unmodifiable(entry.value),
      }),
      sortedGroupDates: List<String>.unmodifiable(sortedDates),
    );
  }

  /// 将日期分组扁平化为单一虚拟列表模型，支持超大规模记录流畅滚动。
  static List<RecordsListItem> flattenGrouped(
    Map<String, List<TimerRecord>> grouped,
    List<String> sortedDates,
    Map<String, bool> expandedOverrides,
    String today,
    String yesterday,
  ) {
    final items = <RecordsListItem>[];
    for (final date in sortedDates) {
      final list = grouped[date];
      if (list == null || list.isEmpty) continue;
      final isExpanded = expandedOverrides.containsKey(date)
          ? expandedOverrides[date]!
          : (date == today || date == yesterday);
      var totalSeconds = 0;
      for (final r in list) {
        totalSeconds += r.duration;
      }
      items.add(
        RecordsDateHeaderItem(
          date: date,
          count: list.length,
          totalSeconds: totalSeconds,
          isExpanded: isExpanded,
        ),
      );
      if (isExpanded) {
        for (var i = 0; i < list.length; i++) {
          items.add(
            RecordsEntryItem(
              record: list[i],
              isFirstInGroup: i == 0,
              isLastInGroup: i == list.length - 1,
            ),
          );
        }
      }
    }
    return items;
  }

  /// 将记录插入按 startTime DESC 排序的缓存列表（绝大多数场景在头部 O(1) 插入）。
  static List<TimerRecord> insertIntoSortedCache(
    List<TimerRecord> existing,
    TimerRecord record,
  ) {
    final next = List<TimerRecord>.from(existing);
    final ms = record.startTime.millisecondsSinceEpoch;
    if (next.isEmpty ||
        ms >= next.first.startTime.millisecondsSinceEpoch) {
      next.insert(0, record);
      return next;
    }
    var low = 0;
    var high = next.length;
    while (low < high) {
      final mid = (low + high) >> 1;
      if (next[mid].startTime.millisecondsSinceEpoch > ms) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    next.insert(low, record);
    return next;
  }

  static List<TimerRecord> removeFromCache(
    List<TimerRecord> existing,
    int id,
  ) {
    return existing.where((r) => r.id != id).toList();
  }

  static List<TimerRecord> updateTagsInCache(
    List<TimerRecord> existing,
    int id,
    List<String>? tags,
  ) {
    final normalizedTags =
        (tags == null || tags.isEmpty) ? null : List<String>.unmodifiable(tags);
    return existing
        .map(
          (r) => r.id == id
              ? TimerRecord(
                  id: r.id,
                  startTime: r.startTime,
                  endTime: r.endTime,
                  duration: r.duration,
                  tags: normalizedTags,
                  date: r.date,
                )
              : r,
        )
        .toList();
  }

  static bool _matchesFilter(
    TimerRecord record,
    String? selectedDate,
    String? selectedTag,
    String normalizedQuery,
  ) {
    if (selectedDate != null && record.date != selectedDate) {
      return false;
    }
    final tags = record.tags;
    if (selectedTag != null) {
      if (tags == null || !tags.contains(selectedTag)) {
        return false;
      }
    }
    if (normalizedQuery.isNotEmpty) {
      final matchesDate = record.date.toLowerCase().contains(normalizedQuery);
      final matchesTag = tags != null &&
          tags.any((t) => t.toLowerCase().contains(normalizedQuery));
      if (!matchesDate && !matchesTag) {
        return false;
      }
    }
    return true;
  }

  static List<HeatmapCell> _buildHeatmap84Days(
    DateTime today,
    Map<String, int> dailyTotals,
  ) {
    // 计算涵盖最近 12 周且对齐周一..周日矩阵的 84 天格子
    final endWeekdayOffset = DateTime.sunday - today.weekday;
    final gridEnd = today.add(Duration(days: endWeekdayOffset));
    final gridStart = gridEnd.subtract(const Duration(days: 83));

    var maxDaySeconds = 0;
    final raw = <({String date, int secs, bool isFuture})>[];
    for (var i = 0; i < 84; i++) {
      final day = gridStart.add(Duration(days: i));
      final dateStr = TimeFormatter.formatDate(day);
      final isFuture = day.isAfter(today);
      final secs = isFuture ? 0 : (dailyTotals[dateStr] ?? 0);
      if (secs > maxDaySeconds) maxDaySeconds = secs;
      raw.add((date: dateStr, secs: secs, isFuture: isFuture));
    }

    return List<HeatmapCell>.unmodifiable(
      raw.map((item) {
        final int level;
        if (item.isFuture || item.secs <= 0 || maxDaySeconds <= 0) {
          level = 0;
        } else {
          final ratio = item.secs / maxDaySeconds;
          if (ratio >= 0.75) {
            level = 4;
          } else if (ratio >= 0.5) {
            level = 3;
          } else if (ratio >= 0.25) {
            level = 2;
          } else {
            level = 1;
          }
        }
        return HeatmapCell(
          date: item.date,
          durationSeconds: item.secs,
          intensityLevel: level,
        );
      }),
    );
  }

  static ({int current, int longest}) _computeStreaks(
    DateTime today,
    String todayStr,
    Map<String, int> dailyTotals,
  ) {
    if (dailyTotals.isEmpty) {
      return (current: 0, longest: 0);
    }

    var cursor = dailyTotals.containsKey(todayStr)
        ? today
        : today.subtract(const Duration(days: 1));
    var currentStreak = 0;
    while (true) {
      final key = TimeFormatter.formatDate(cursor);
      if (!dailyTotals.containsKey(key)) break;
      currentStreak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }

    // 计算历史最长连续天数
    final parsedDays = dailyTotals.keys
        .map(DateTime.tryParse)
        .whereType<DateTime>()
        .map((d) => DateTime(d.year, d.month, d.day))
        .toSet()
        .toList()
      ..sort();

    var longest = 0;
    var running = 0;
    DateTime? prev;
    for (final day in parsedDays) {
      if (prev != null && day.difference(prev).inDays == 1) {
        running++;
      } else {
        running = 1;
      }
      if (running > longest) longest = running;
      prev = day;
    }

    return (current: currentStreak, longest: longest);
  }
}
