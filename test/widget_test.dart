import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:timer_app/main.dart';
import 'package:timer_app/models/timer_record.dart';
import 'package:timer_app/providers/records_provider.dart';
import 'package:timer_app/providers/theme_provider.dart';
import 'package:timer_app/providers/timer_provider.dart';
import 'package:timer_app/screens/records_screen.dart';
import 'package:timer_app/screens/statistics_screen.dart';
import 'package:timer_app/services/database_service.dart';
import 'package:timer_app/theme/app_theme.dart';
import 'package:timer_app/utils/time_formatter.dart';

void main() {
  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    await initializeDateFormatting('zh_CN', null);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    DatabaseService.instance.databasePathOverride = inMemoryDatabasePath;
  });

  tearDown(() async {
    await DatabaseService.instance.close();
    DatabaseService.instance.databasePathOverride = null;
  });

  testWidgets('Timer app smoke test', (WidgetTester tester) async {
    await tester.runAsync(() => DatabaseService.instance.database);
    await tester.pumpWidget(const MyApp());
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();

    expect(find.text('00:00:00'), findsOneWidget);
    expect(find.text('开始计时'), findsOneWidget);
  });

  testWidgets('Timer provider test', (WidgetTester tester) async {
    final timerProvider = TimerProvider();

    expect(timerProvider.isRunning, false);
    expect(timerProvider.elapsedSeconds, 0);
    expect(timerProvider.formattedTime, '00:00:00');

    timerProvider.setTags(['测试任务']);
    expect(timerProvider.tags, ['测试任务']);

    timerProvider.startTimer();
    expect(timerProvider.isRunning, true);
    expect(timerProvider.startTime, isNotNull);

    timerProvider.pauseTimer();
    expect(timerProvider.isRunning, false);

    timerProvider.resetTimer();
    expect(timerProvider.isRunning, false);
    expect(timerProvider.elapsedSeconds, 0);
    expect(timerProvider.tags, isEmpty);

    timerProvider.dispose();
  });

  testWidgets('Countdown completes and saves a record', (tester) async {
    var alertCount = 0;
    final timerProvider = TimerProvider(
      playCountdownAlert: () async => alertCount++,
    );

    timerProvider.setCountdownMode(true);
    timerProvider.setCountdownDuration(1);
    expect(timerProvider.formattedTime, '00:00:01');

    final saved = await tester.runAsync(() async {
      final completed = timerProvider.countdownCompleted.first;
      timerProvider.startTimer();
      return completed.timeout(const Duration(seconds: 5));
    });

    expect(saved, true);
    expect(alertCount, 1);
    expect(timerProvider.isRunning, false);
    expect(timerProvider.startTime, isNull);

    timerProvider.dispose();
  });

  test('TimerRecord encodes and decodes tags with commas and legacy format', () {
    final now = DateTime(2026, 12, 4, 10, 0);
    final record = TimerRecord(
      startTime: now,
      duration: 90,
      tags: ['阅读, 笔记', '专注'],
      date: '2026-12-04',
    );

    final restored = TimerRecord.fromMap(record.toMap());
    expect(restored.tags, ['阅读, 笔记', '专注']);

    final legacy = TimerRecord.fromMap({
      'id': 1,
      'startTime': now.millisecondsSinceEpoch,
      'endTime': null,
      'duration': 60,
      'tags': '工作,学习',
      'date': '2026-12-04',
    });
    expect(legacy.tags, ['工作', '学习']);
  });

  test('TimerProvider ignores sub-second stop to prevent 0s records', () async {
    var savedCallbacks = 0;
    final provider = TimerProvider(onRecordSaved: () => savedCallbacks++);

    provider.startTimer();
    final saved = await provider.stopTimer();

    expect(saved, false);
    expect(provider.errorMessage, isNull);
    expect(provider.startTime, isNull);
    expect(savedCallbacks, 0);

    provider.dispose();
  });

  test(
    'Countdown completion guards against concurrent syncWithClock calls',
    () async {
      var alertCount = 0;
      late TimerProvider timerProvider;
      timerProvider = TimerProvider(
        playCountdownAlert: () async {
          alertCount++;
          timerProvider.syncWithClock();
        },
      );

      timerProvider.setCountdownMode(true);
      timerProvider.setCountdownDuration(1);

      final events = <bool>[];
      final sub = timerProvider.countdownCompleted.listen(events.add);

      timerProvider.startTimer();
      await Future<void>.delayed(const Duration(milliseconds: 1150));
      timerProvider.syncWithClock();
      await Future<void>.delayed(const Duration(milliseconds: 50));

      await sub.cancel();
      expect(alertCount, 1);
      expect(events, [true]);
      expect(timerProvider.isRunning, false);

      timerProvider.dispose();
    },
  );

  test('TimerProvider persists and restores preferences', () async {
    final provider1 = TimerProvider();
    provider1.setCountdownMode(true);
    provider1.setCountdownDuration(120);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    provider1.dispose();

    final provider2 = TimerProvider();
    await provider2.loadPreferences();
    expect(provider2.isCountdown, true);
    expect(provider2.countdownDurationSeconds, 120);
    provider2.dispose();
  });

  test(
    'RecordsProvider silent loadAll emits once and guards against post-dispose notify',
    () async {
      final recordsProvider = RecordsProvider();
      await recordsProvider.loadAll();

      final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
      await DatabaseService.instance.insertRecord(
        TimerRecord(
          startTime: DateTime.now().subtract(const Duration(minutes: 2)),
          endTime: DateTime.now(),
          duration: 120,
          tags: ['同步测试'],
          date: today,
        ),
      );

      var notifyCount = 0;
      recordsProvider.addListener(() => notifyCount++);

      await recordsProvider.loadAll(silent: true);

      expect(notifyCount, 1);
      expect(recordsProvider.todayRecords.length, 1);
      expect(recordsProvider.records.length, 1);
      expect(recordsProvider.dailyStats[today], 120);

      recordsProvider.dispose();
      await expectLater(recordsProvider.loadAll(silent: true), completes);
      await expectLater(recordsProvider.loadStats(), completes);
    },
  );

  testWidgets(
    'RecordsScreen and StatisticsScreen reflect records and sync after delete',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final now = DateTime.now();
      final today = DateFormat('yyyy-MM-dd').format(now);
      late int insertedId;

      await tester.runAsync(() async {
        insertedId = await DatabaseService.instance.insertRecord(
          TimerRecord(
            startTime: now.subtract(const Duration(minutes: 2)),
            endTime: now,
            duration: 120,
            tags: ['深度工作'],
            date: today,
          ),
        );
      });

      final recordsProvider = RecordsProvider();
      await tester.runAsync(() => recordsProvider.loadAll());

      await tester.pumpWidget(
        ChangeNotifierProvider<RecordsProvider>.value(
          value: recordsProvider,
          child: MaterialApp(
            theme: buildAppTheme(),
            home: const Scaffold(
              body: Column(
                children: [
                  Expanded(child: RecordsScreen()),
                  Expanded(child: StatisticsScreen()),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('深度工作'), findsAtLeastNWidgets(2));
      expect(find.text('2分0秒'), findsAtLeastNWidgets(2));
      expect(find.text('覆盖 1 天'), findsOneWidget);
      expect(find.text('连续 1 天'), findsOneWidget);
      expect(find.text('近 7 天趋势'), findsOneWidget);
      expect(find.text('标签分布'), findsOneWidget);

      final deleted = await tester.runAsync(
        () => recordsProvider.deleteRecord(insertedId),
      );
      expect(deleted, true);
      await tester.pump();

      expect(find.text('暂无计时记录'), findsOneWidget);
      expect(find.text('完成第一次计时后，记录会显示在这里。'), findsOneWidget);

      recordsProvider.dispose();
    },
  );

  test('TimeFormatter.formatDurationCompactChinese formats durations', () {
    expect(TimeFormatter.formatDurationCompactChinese(45), '45秒');
    expect(TimeFormatter.formatDurationCompactChinese(125), '2分5秒');
    expect(TimeFormatter.formatDurationCompactChinese(3665), '1小时1分');
  });

  test('ThemeProvider cycles modes and persists preference', () async {
    final theme1 = ThemeProvider();
    expect(theme1.themeMode, ThemeMode.system);

    theme1.cycleThemeMode();
    expect(theme1.themeMode, ThemeMode.light);

    theme1.cycleThemeMode();
    expect(theme1.themeMode, ThemeMode.dark);

    await Future<void>.delayed(const Duration(milliseconds: 20));
    theme1.dispose();

    final theme2 = ThemeProvider();
    await theme2.loadPreferences();
    expect(theme2.themeMode, ThemeMode.dark);

    theme2.cycleThemeMode();
    expect(theme2.themeMode, ThemeMode.system);
    theme2.dispose();
  });

  test(
    'TimerProvider recovers session, persists custom tags, and fires keep-screen-on & notification hooks',
    () async {
      final keepScreenHistory = <bool>[];
      var scheduleCount = 0;
      var cancelCount = 0;

      final provider1 = TimerProvider(
        onKeepScreenOnChanged: (enabled) async =>
            keepScreenHistory.add(enabled),
        onScheduleNotification: (_) async => scheduleCount++,
        onCancelNotification: () async => cancelCount++,
      );

      provider1.setKeepScreenOn(true);
      provider1.addCustomTag('冥想');
      expect(provider1.customTags, ['冥想']);
      expect(provider1.tags, ['冥想']);

      provider1.setCountdownMode(true);
      provider1.setCountdownDuration(300);
      provider1.startTimer();

      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(keepScreenHistory, [true]);
      expect(scheduleCount, 1);
      provider1.dispose();

      // 模拟冷启动后重新构造 TimerProvider 恢复未完成会话
      final keepScreenRestored = <bool>[];
      var scheduleRestored = 0;
      final provider2 = TimerProvider(
        onKeepScreenOnChanged: (enabled) async =>
            keepScreenRestored.add(enabled),
        onScheduleNotification: (_) async => scheduleRestored++,
        onCancelNotification: () async => cancelCount++,
      );

      await provider2.loadPreferences();
      expect(provider2.consumeRestoredFlag(), true);
      expect(provider2.consumeRestoredFlag(), false);
      expect(provider2.keepScreenOn, true);
      expect(keepScreenRestored, [true]);
      expect(provider2.customTags, ['冥想']);
      expect(provider2.tags, ['冥想']);
      expect(provider2.isCountdown, true);
      expect(provider2.countdownDurationSeconds, 300);
      expect(provider2.isRunning, true);
      expect(scheduleRestored, 1);

      provider2.pauseTimer();
      expect(cancelCount, greaterThanOrEqualTo(1));

      provider2.removeCustomTag('冥想');
      expect(provider2.customTags, isEmpty);

      provider2.resetTimer();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      provider2.dispose();
    },
  );

  test(
    'RecordsProvider supports tag filtering, tag updates, restoreRecord undo, insights, and JSON export',
    () async {
      final now = DateTime.now();
      final today = DateFormat('yyyy-MM-dd').format(now);
      final yesterday = DateFormat('yyyy-MM-dd')
          .format(now.subtract(const Duration(days: 1)));

      final id1 = await DatabaseService.instance.insertRecord(
        TimerRecord(
          startTime: now.subtract(const Duration(minutes: 5)),
          endTime: now,
          duration: 300,
          tags: ['学习'],
          date: today,
        ),
      );
      await DatabaseService.instance.insertRecord(
        TimerRecord(
          startTime: now.subtract(const Duration(days: 1, minutes: 3)),
          endTime: now.subtract(const Duration(days: 1)),
          duration: 180,
          tags: null,
          date: yesterday,
        ),
      );

      final provider = RecordsProvider();
      await provider.loadAll();

      expect(provider.todayTotalDuration, 300);
      expect(provider.currentStreakDays, 2);
      expect(provider.last7DaysStats.length, 7);
      expect(provider.last7DaysStats.last.durationSeconds, 300);
      expect(provider.tagStats.first.tag, '学习');
      expect(provider.tagStats.last.tag, '未分类');

      // 按标签筛选
      await provider.setSelectedTag('学习');
      expect(provider.records.length, 1);
      expect(provider.records.first.id, id1);

      // 事后更新标签
      final updated = await provider.updateRecordTags(id1, ['学习', '复盘']);
      expect(updated, true);
      expect(provider.availableFilterTags, containsAll(['学习', '复盘']));

      await provider.setSelectedTag(null);
      expect(provider.records.length, 2);

      // 删除后撤销恢复
      final target = provider.records.firstWhere((r) => r.id == id1);
      await provider.deleteRecord(id1);
      expect(provider.records.length, 1);

      final restored = await provider.restoreRecord(target);
      expect(restored, true);
      expect(provider.records.length, 2);

      // JSON 备份导出
      final decoded = jsonDecode(provider.exportRecordsAsJson()) as Map;
      expect(decoded['totalCount'], 2);
      expect((decoded['records'] as List).length, 2);

      provider.dispose();
    },
  );

  testWidgets('Dark theme renders MyApp and StatisticsScreen insights cleanly', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final now = DateTime.now();
    final today = DateFormat('yyyy-MM-dd').format(now);
    await tester.runAsync(() async {
      await DatabaseService.instance.insertRecord(
        TimerRecord(
          startTime: now.subtract(const Duration(minutes: 4)),
          endTime: now,
          duration: 240,
          tags: ['夜间阅读'],
          date: today,
        ),
      );
    });

    final recordsProvider = RecordsProvider();
    await tester.runAsync(() => recordsProvider.loadAll());

    final themeProvider = ThemeProvider()..setThemeMode(ThemeMode.dark);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<ThemeProvider>.value(value: themeProvider),
          ChangeNotifierProvider<RecordsProvider>.value(value: recordsProvider),
        ],
        child: MaterialApp(
          theme: buildAppTheme(),
          darkTheme: buildDarkAppTheme(),
          themeMode: themeProvider.themeMode,
          home: const StatisticsScreen(),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('近 7 天趋势'), findsOneWidget);
    expect(find.text('标签分布'), findsOneWidget);
    expect(find.text('夜间阅读'), findsOneWidget);
    expect(find.text('连续 1 天'), findsOneWidget);

    recordsProvider.dispose();
    themeProvider.dispose();
  });

  test(
    'RecordsProvider imports JSON backup with deduplication and validation',
    () async {
      final now = DateTime.now();
      final today = DateFormat('yyyy-MM-dd').format(now);
      final id1 = await DatabaseService.instance.insertRecord(
        TimerRecord(
          startTime: now.subtract(const Duration(minutes: 10)),
          endTime: now.subtract(const Duration(minutes: 5)),
          duration: 300,
          tags: ['备份测试'],
          date: today,
        ),
      );
      final id2 = await DatabaseService.instance.insertRecord(
        TimerRecord(
          startTime: now.subtract(const Duration(minutes: 4)),
          endTime: now,
          duration: 240,
          tags: ['复习'],
          date: today,
        ),
      );

      final provider = RecordsProvider();
      await provider.loadAll();
      final backupJson = provider.exportRecordsAsJson();

      // 清空本地记录后重新导入
      await provider.deleteRecord(id1);
      await provider.deleteRecord(id2);
      expect(provider.records, isEmpty);

      final firstImport = await provider.importRecordsFromJson(backupJson);
      expect(firstImport.hasError, false);
      expect(firstImport.importedCount, 2);
      expect(firstImport.duplicateCount, 0);
      expect(firstImport.skippedCount, 0);
      expect(provider.records.length, 2);

      // 重复导入同一份备份：全部去重
      final duplicateImport = await provider.importRecordsFromJson(backupJson);
      expect(duplicateImport.hasError, false);
      expect(duplicateImport.importedCount, 0);
      expect(duplicateImport.duplicateCount, 2);
      expect(duplicateImport.skippedCount, 0);

      // 含无效条目的混合数组
      final mixedPayload = jsonEncode({
        'records': [
          {
            'startTime': now.subtract(const Duration(hours: 1)).toIso8601String(),
            'duration': 180,
            'tags': ['新条目'],
          },
          {'startTime': 'not-a-date', 'duration': 60},
          {'startTime': now.toIso8601String(), 'duration': 0},
        ],
      });
      final mixedImport = await provider.importRecordsFromJson(mixedPayload);
      expect(mixedImport.hasError, false);
      expect(mixedImport.importedCount, 1);
      expect(mixedImport.skippedCount, 2);
      expect(provider.records.length, 3);

      // 非法 JSON 返回错误
      final invalidImport = await provider.importRecordsFromJson('{invalid');
      expect(invalidImport.hasError, true);

      provider.dispose();
    },
  );

  testWidgets(
    'StatisticsScreen shows import backup action in empty state and imports records',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final recordsProvider = RecordsProvider();
      await tester.runAsync(() => recordsProvider.loadAll());

      await tester.pumpWidget(
        ChangeNotifierProvider<RecordsProvider>.value(
          value: recordsProvider,
          child: MaterialApp(
            theme: buildAppTheme(),
            home: const StatisticsScreen(),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('完成第一次计时后，这里会显示你的专注趋势。'), findsOneWidget);
      expect(find.byTooltip('导入 JSON 备份'), findsOneWidget);

      await tester.tap(find.byTooltip('导入 JSON 备份'));
      await tester.pumpAndSettle();

      final now = DateTime.now();
      final backupPayload = jsonEncode({
        'records': [
          {
            'startTime': now.subtract(const Duration(minutes: 3)).toIso8601String(),
            'endTime': now.toIso8601String(),
            'duration': 180,
            'tags': ['导入测试'],
          },
        ],
      });

      await tester.enterText(find.byType(TextField), backupPayload);
      await tester.pump();

      final synced = Completer<void>();
      void onProviderChanged() {
        if (recordsProvider.records.isNotEmpty &&
            recordsProvider.dailyStats.isNotEmpty &&
            !synced.isCompleted) {
          synced.complete();
        }
      }
      recordsProvider.addListener(onProviderChanged);

      await tester.tap(find.text('导入'));
      await tester.pump();
      for (var i = 0; i < 40 && !synced.isCompleted; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)),
        );
        await tester.pump();
      }
      recordsProvider.removeListener(onProviderChanged);
      expect(synced.isCompleted, true);
      await tester.pumpAndSettle();

      expect(find.text('近 7 天趋势'), findsOneWidget);
      expect(find.text('标签分布'), findsOneWidget);
      expect(find.text('导入测试'), findsOneWidget);

      recordsProvider.dispose();
    },
  );
}
