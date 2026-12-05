class TimeFormatter {
  static const _weekdays = [
    '星期一',
    '星期二',
    '星期三',
    '星期四',
    '星期五',
    '星期六',
    '星期日',
  ];

  static String _two(int value) => value < 10 ? '0$value' : '$value';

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
    return '${_two(dateTime.hour)}:${_two(dateTime.minute)}';
  }

  static String formatDateTime(DateTime dateTime) {
    return '${_two(dateTime.hour)}:${_two(dateTime.minute)}:${_two(dateTime.second)}';
  }

  static String formatDate(DateTime dateTime) {
    final year = dateTime.year.toString().padLeft(4, '0');
    return '$year-${_two(dateTime.month)}-${_two(dateTime.day)}';
  }

  static String formatHeaderDate(DateTime dateTime) {
    return '${dateTime.month}月${dateTime.day}日 ${_weekdays[dateTime.weekday - 1]}';
  }

  static DateTime? _parseFastDate(String dateStr) {
    if (dateStr.length == 10 &&
        dateStr.codeUnitAt(4) == 45 &&
        dateStr.codeUnitAt(7) == 45) {
      final year = int.tryParse(dateStr.substring(0, 4));
      final month = int.tryParse(dateStr.substring(5, 7));
      final day = int.tryParse(dateStr.substring(8, 10));
      if (year != null && month != null && day != null) {
        return DateTime(year, month, day);
      }
    }
    return DateTime.tryParse(dateStr);
  }

  static int? _cachedDayStamp;
  static String _cachedTodayStr = '';
  static String _cachedYesterdayStr = '';

  static void _ensureDayCache() {
    final now = DateTime.now();
    final stamp = now.year * 10000 + now.month * 100 + now.day;
    if (_cachedDayStamp == stamp) return;
    _cachedDayStamp = stamp;
    final today = DateTime(now.year, now.month, now.day);
    _cachedTodayStr = formatDate(today);
    _cachedYesterdayStr = formatDate(today.subtract(const Duration(days: 1)));
  }

  static String formatDisplayDate(String dateStr) {
    _ensureDayCache();
    if (dateStr == _cachedTodayStr && dateStr.length == 10) {
      return '今天 (${dateStr.substring(5)})';
    }
    if (dateStr == _cachedYesterdayStr && dateStr.length == 10) {
      return '昨天 (${dateStr.substring(5)})';
    }

    final date = _parseFastDate(dateStr);
    if (date == null) return dateStr;

    return '${date.year}年${_two(date.month)}月${_two(date.day)}日 ${_weekdays[date.weekday - 1]}';
  }

  static String formatDisplayDateSimple(String dateStr) {
    final date = _parseFastDate(dateStr);
    if (date == null) return dateStr;
    return '${_two(date.month)}月${_two(date.day)}日 ${_weekdays[date.weekday - 1]}';
  }

  static String formatTimerDisplay(int elapsedMilliseconds) {
    final totalSeconds = elapsedMilliseconds ~/ 1000;
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;

    return '${_two(hours)}:${_two(minutes)}:${_two(seconds)}';
  }
}
