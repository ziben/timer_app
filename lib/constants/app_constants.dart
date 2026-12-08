class AppConstants {
  // Timer相关常量
  static const int timerUpdateIntervalMs = 100;
  static const int minimumDurationThreshold = 15; // 秒

  // UI相关常量
  static const double cardMargin = 8.0;
  static const double defaultPadding = 16.0;
  static const double borderRadius = 8.0;
  static const double chipSpacing = 6.0;

  // 动画相关常量
  static const int animationDurationMs = 300;
  static const double scaleFactorActive = 1.05;
  static const double scaleFactorInactive = 1.0;

  // 数据库相关常量
  static const String databaseName = 'timer_app.db';
  static const int databaseVersion = 2;
  static const String tableName = 'timer_records';

  // 日期格式常量
  static const String dateFormat = 'yyyy-MM-dd';
  static const String timeFormat = 'HH:mm:ss';
  static const String displayTimeFormat = 'HH:mm';
  static const String displayDateFormat = 'MM月dd日 EEEE';
  static const String fullDateFormat = 'yyyy年MM月dd日 EEEE';

  // 预制标签
  static const List<String> presetTags = [
    '拉伸',
    '学习',
    '工作',
    '休息',
    '运动',
    '阅读',
  ];

  // 应用信息常量
  static const String appName = '计时助手';
  static const String appVersion = '1.2.2';
  static const String appBuildNumber = '20261211';
  static int get appBuildNumberValue => int.parse(appBuildNumber);
  static const String appTagline = '专注计时与每日统计工具';
  static String get fullVersion => 'v$appVersion ($appBuildNumber)';
}
