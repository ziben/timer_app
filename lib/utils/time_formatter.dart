import 'package:intl/intl.dart';
import '../constants/app_constants.dart';

class TimeFormatter {
  static String formatDuration(int seconds) {
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    final secs = seconds % 60;

    if (hours > 0) {
      return '${hours}h ${minutes}m ${secs}s';
    } else if (minutes > 0) {
      return '${minutes}m ${secs}s';
    } else {
      return '${secs}s';
    }
  }

  static String formatDurationChinese(int seconds) {
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    final secs = seconds % 60;

    if (hours > 0) {
      return '$hours小时$minutes分钟$secs秒';
    } else if (minutes > 0) {
      return '$minutes分钟$secs秒';
    } else {
      return '$secs秒';
    }
  }

  static String formatDurationCompactChinese(int seconds) {
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    final secs = seconds % 60;
    if (hours > 0) return '$hours小时$minutes分';
    if (minutes > 0) return '$minutes分$secs秒';
    return '$secs秒';
  }

  static String formatTime(DateTime dateTime) {
    return DateFormat(AppConstants.displayTimeFormat).format(dateTime);
  }

  static String formatDateTime(DateTime dateTime) {
    return DateFormat(AppConstants.timeFormat).format(dateTime);
  }

  static String formatDate(DateTime dateTime) {
    return DateFormat(AppConstants.dateFormat).format(dateTime);
  }

  static String formatDisplayDate(String dateStr) {
    try {
      final date = DateTime.parse(dateStr);
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final yesterday = today.subtract(const Duration(days: 1));
      final recordDate = DateTime(date.year, date.month, date.day);

      if (recordDate == today) {
        return '今天 (${DateFormat('MM-dd').format(date)})';
      } else if (recordDate == yesterday) {
        return '昨天 (${DateFormat('MM-dd').format(date)})';
      } else {
        return DateFormat(AppConstants.fullDateFormat, 'zh_CN').format(date);
      }
    } catch (e) {
      return dateStr;
    }
  }

  static String formatDisplayDateSimple(String dateStr) {
    try {
      final date = DateTime.parse(dateStr);
      return DateFormat(AppConstants.displayDateFormat, 'zh_CN').format(date);
    } catch (e) {
      return dateStr;
    }
  }

  static String formatTimerDisplay(int elapsedMilliseconds) {
    final totalSeconds = elapsedMilliseconds ~/ 1000;
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;

    return '${hours.toString().padLeft(2, '0')}:'
        '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }
}
