import 'dart:convert';

import '../utils/time_formatter.dart';

class TimerRecord {
  final int? id;
  final DateTime startTime;
  final DateTime? endTime;
  final int duration; // 持续时间（秒）
  final List<String>? tags;
  final String date; // YYYY-MM-DD格式

  TimerRecord({
    this.id,
    required this.startTime,
    this.endTime,
    required this.duration,
    this.tags,
    required this.date,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'startTime': startTime.millisecondsSinceEpoch,
      'endTime': endTime?.millisecondsSinceEpoch,
      'duration': duration,
      'tags': tags != null ? jsonEncode(tags) : null,
      'date': date,
    };
  }

  factory TimerRecord.fromMap(Map<String, dynamic> map) {
    return TimerRecord(
      id: map['id'],
      startTime: DateTime.fromMillisecondsSinceEpoch(map['startTime']),
      endTime: map['endTime'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['endTime'])
          : null,
      duration: map['duration'],
      tags: _decodeTags(map['tags'], map['description']),
      date: map['date'],
    );
  }

  static List<String>? _decodeTags(dynamic rawTags, dynamic rawDescription) {
    if (rawTags is String && rawTags.isNotEmpty) {
      if (rawTags.startsWith('[')) {
        try {
          final decoded = jsonDecode(rawTags);
          if (decoded is List) {
            return decoded.map((e) => e.toString()).toList();
          }
        } catch (_) {
          // 回退到旧版逗号分隔格式
        }
      }
      return rawTags
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }
    if (rawDescription is String && rawDescription.isNotEmpty) {
      return [rawDescription];
    }
    return null;
  }

  String get formattedDuration {
    return TimeFormatter.formatDuration(duration);
  }
}
