import 'package:flutter/foundation.dart';

import '../../models/timer_record.dart';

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

@immutable
class HeatmapCell {
  const HeatmapCell({
    required this.date,
    required this.durationSeconds,
    required this.intensityLevel,
  });

  final String date;
  final int durationSeconds;
  final int intensityLevel; // 0..4
}

@immutable
class WeeklyComparison {
  const WeeklyComparison({
    required this.thisWeekSeconds,
    required this.prevWeekSeconds,
    required this.deltaRatio,
  });

  final int thisWeekSeconds;
  final int prevWeekSeconds;
  final double? deltaRatio;
}

/// 记录页扁平化虚拟列表条目（分组日期头或单条记录）。
@immutable
sealed class RecordsListItem {
  const RecordsListItem();
}

@immutable
final class RecordsDateHeaderItem extends RecordsListItem {
  const RecordsDateHeaderItem({
    required this.date,
    required this.count,
    required this.totalSeconds,
    required this.isExpanded,
  });

  final String date;
  final int count;
  final int totalSeconds;
  final bool isExpanded;
}

@immutable
final class RecordsEntryItem extends RecordsListItem {
  const RecordsEntryItem({
    required this.record,
    required this.isFirstInGroup,
    required this.isLastInGroup,
  });

  final TimerRecord record;
  final bool isFirstInGroup;
  final bool isLastInGroup;
}
