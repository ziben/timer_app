import 'dart:convert';

import '../../core/utils/isolate_json.dart';
import '../../models/timer_record.dart';
import '../../utils/time_formatter.dart';
import '../entities/focus_insights.dart';

/// 备份编解码与去重校验纯领域服务。
class BackupCodec {
  const BackupCodec._();

  static Map<String, Object?> buildExportPayload(List<TimerRecord> records) {
    return {
      'exportedAt': DateTime.now().toIso8601String(),
      'totalCount': records.length,
      'records': records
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
  }

  static String encodeSync(List<TimerRecord> records) {
    return const JsonEncoder.withIndent('  ')
        .convert(buildExportPayload(records));
  }

  static Future<String> encodeAsync(List<TimerRecord> records) {
    return encodeJsonSmart(
      buildExportPayload(records),
      itemCountHint: records.length,
    );
  }

  static Future<
      ({
        List<TimerRecord> toInsert,
        ImportBackupResult summary,
      })> parseAndDeduplicate(
    String rawJson,
    List<TimerRecord> existingRecords,
  ) async {
    final trimmed = rawJson.trim();
    if (trimmed.isEmpty) {
      return (
        toInsert: const <TimerRecord>[],
        summary: const ImportBackupResult(
          importedCount: 0,
          duplicateCount: 0,
          skippedCount: 0,
          errorMessage: '请先粘贴 JSON 备份内容',
        ),
      );
    }

    dynamic decoded;
    try {
      decoded = await decodeJsonSmart(trimmed);
    } on FormatException {
      return (
        toInsert: const <TimerRecord>[],
        summary: const ImportBackupResult(
          importedCount: 0,
          duplicateCount: 0,
          skippedCount: 0,
          errorMessage: 'JSON 格式无效，请检查备份内容',
        ),
      );
    }

    final List<dynamic>? rawRecords;
    if (decoded is Map && decoded['records'] is List) {
      rawRecords = decoded['records'] as List<dynamic>;
    } else if (decoded is List) {
      rawRecords = decoded;
    } else {
      return (
        toInsert: const <TimerRecord>[],
        summary: const ImportBackupResult(
          importedCount: 0,
          duplicateCount: 0,
          skippedCount: 0,
          errorMessage: '未找到有效的 records 记录列表',
        ),
      );
    }

    final existingKeys = existingRecords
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

    return (
      toInsert: toInsert,
      summary: ImportBackupResult(
        importedCount: toInsert.length,
        duplicateCount: duplicateCount,
        skippedCount: skippedCount,
      ),
    );
  }

  static DateTime? _parseImportDateTime(dynamic raw) {
    if (raw is String) {
      return DateTime.tryParse(raw);
    }
    if (raw is int) {
      return DateTime.fromMillisecondsSinceEpoch(raw);
    }
    return null;
  }

  static List<String>? _parseImportTags(dynamic raw) {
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
}
