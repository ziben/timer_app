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
      'tags': tags != null ? tags!.join(',') : null,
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
      tags: map['tags'] != null
          ? (map['tags'] as String).split(',')
          : (map['description'] != null
              ? [map['description'] as String]
              : null),
      date: map['date'],
    );
  }

  String get formattedDuration {
    return TimeFormatter.formatDuration(duration);
  }
}
