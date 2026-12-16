import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
import 'package:timer_app/screens/about_screen.dart';
import 'package:timer_app/screens/records_screen.dart';
import 'package:timer_app/screens/statistics_screen.dart';
import 'package:timer_app/screens/timer_screen.dart';
import 'package:timer_app/services/alert_service.dart';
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
    var now = DateTime(2026, 12, 5, 10, 0, 0);
    final timerProvider = TimerProvider(
      playCountdownAlert: () async => alertCount++,
      clock: () => now,
    );

    timerProvider.setCountdownMode(true);
    timerProvider.setCountdownDuration(1);
    expect(timerProvider.formattedTime, '00:00:01');

    final saved = await tester.runAsync(() async {
      final completed = timerProvider.countdownCompleted.first;
      timerProvider.startTimer();
      now = now.add(const Duration(seconds: 2));
      timerProvider.syncWithClock();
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
      var now = DateTime(2026, 12, 5, 10, 0, 0);
      late TimerProvider timerProvider;
      timerProvider = TimerProvider(
        playCountdownAlert: () async {
          alertCount++;
          timerProvider.syncWithClock();
        },
        clock: () => now,
      );

      timerProvider.setCountdownMode(true);
      timerProvider.setCountdownDuration(1);

      final events = <bool>[];
      final sub = timerProvider.countdownCompleted.listen(events.add);

      timerProvider.startTimer();
      now = now.add(const Duration(seconds: 2));
      timerProvider.syncWithClock();
      timerProvider.syncWithClock();
      await Future<void>.delayed(const Duration(milliseconds: 30));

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

  test(
    'RecordsProvider adds manual record and persists daily goal progress',
    () async {
      final provider = RecordsProvider();
      await provider.loadAll();
      expect(provider.dailyGoalMinutes, 60);
      expect(provider.todayGoalProgress, 0.0);

      final now = DateTime.now();
      final ok = await provider.addManualRecord(
        startTime: now.subtract(const Duration(minutes: 30)),
        durationSeconds: 1800,
        tags: ['补录', '  '],
      );
      expect(ok, true);
      expect(provider.todayTotalDuration, 1800);
      expect(provider.todayGoalProgress, 0.5);
      expect(provider.isTodayGoalReached, false);

      provider.setDailyGoalMinutes(30);
      expect(provider.todayGoalProgress, 1.0);
      expect(provider.isTodayGoalReached, true);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      provider.dispose();

      final provider2 = RecordsProvider();
      await provider2.loadGoalPreference();
      expect(provider2.dailyGoalMinutes, 30);

      provider2.setDailyGoalMinutes(0);
      expect(provider2.todayGoalProgress, 0.0);
      expect(provider2.isTodayGoalReached, false);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      provider2.dispose();
    },
  );

  test(
    'TimerProvider pomodoro cycle transitions focus -> break -> focus without saving break',
    () async {
      var alertCount = 0;
      var now = DateTime(2026, 12, 5, 10, 0, 0);
      final provider = TimerProvider(
        playCountdownAlert: () async => alertCount++,
        clock: () => now,
      );
      final phases = <String>[];
      final sub = provider.phaseNotifications.listen(phases.add);

      provider.setPomodoroEnabled(true);
      expect(provider.isCountdown, true);
      provider.setCountdownDuration(1);
      provider.setBreakDurationSeconds(1);
      provider.setTags(['番茄测试']);

      provider.startTimer();
      now = now.add(const Duration(seconds: 2));
      provider.syncWithClock();
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(provider.isBreakPhase, true);
      expect(provider.completedPomodoroCycles, 1);
      expect(provider.isRunning, true);
      expect(provider.tags, ['番茄测试']);
      expect((await DatabaseService.instance.getAllRecords()).length, 1);

      now = now.add(const Duration(seconds: 2));
      provider.syncWithClock();
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(provider.isBreakPhase, false);
      expect(provider.isRunning, true);
      expect((await DatabaseService.instance.getAllRecords()).length, 1);
      expect(phases.length, 2);
      expect(alertCount, 2);

      // 测试非自动衔接下的跳过休息
      provider.resetTimer();
      provider.setAutoStartNextPhase(false);
      provider.setCountdownDuration(1);
      provider.setBreakDurationSeconds(5);
      provider.startTimer();
      now = now.add(const Duration(seconds: 2));
      provider.syncWithClock();
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(provider.isBreakPhase, true);
      expect(provider.isRunning, false);

      provider.skipBreak();
      expect(provider.isBreakPhase, false);
      expect(provider.isRunning, false);
      expect(provider.countdownDurationSeconds, 1);

      await sub.cancel();
      provider.resetTimer();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      provider.dispose();
    },
  );

  test(
    'TimerProvider persists pomodoro settings and restores break session',
    () async {
      var now = DateTime(2026, 12, 5, 10, 0, 0);
      final provider1 = TimerProvider(
        playCountdownAlert: () async {},
        clock: () => now,
      );
      provider1.setPomodoroEnabled(true);
      provider1.setBreakDurationMinutes(10);
      provider1.setCountdownDuration(1);
      provider1.startTimer();

      now = now.add(const Duration(seconds: 2));
      provider1.syncWithClock();
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(provider1.isBreakPhase, true);
      expect(provider1.completedPomodoroCycles, 1);
      provider1.dispose();

      final provider2 = TimerProvider(
        playCountdownAlert: () async {},
        clock: () => now,
      );
      await provider2.loadPreferences();
      expect(provider2.pomodoroEnabled, true);
      expect(provider2.breakDurationMinutes, 10);
      expect(provider2.isBreakPhase, true);
      expect(provider2.completedPomodoroCycles, 1);
      expect(provider2.isRunning, true);

      provider2.resetTimer();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      provider2.dispose();
    },
  );

  testWidgets(
    'RecordsScreen manual entry sheet and TimerScreen daily goal / pomodoro UI work',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final recordsProvider = RecordsProvider();
      await tester.runAsync(() => recordsProvider.loadAll());
      final themeProvider = ThemeProvider();
      final timerProvider = TimerProvider();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<ThemeProvider>.value(value: themeProvider),
            ChangeNotifierProvider<RecordsProvider>.value(
              value: recordsProvider,
            ),
            ChangeNotifierProvider<TimerProvider>.value(value: timerProvider),
          ],
          child: MaterialApp(
            theme: buildAppTheme(),
            home: const TimerScreen(),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('今日目标'), findsOneWidget);
      await tester.tap(find.text('倒计时'));
      await tester.pumpAndSettle();
      expect(find.text('番茄循环'), findsOneWidget);

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(find.text('自动衔接下一轮'), findsOneWidget);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<RecordsProvider>.value(
              value: recordsProvider,
            ),
            ChangeNotifierProvider<TimerProvider>.value(value: timerProvider),
          ],
          child: MaterialApp(
            theme: buildAppTheme(),
            home: const RecordsScreen(),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.byTooltip('手动补录记录'));
      await tester.pumpAndSettle();
      expect(find.text('补录记录'), findsOneWidget);

      await tester.tap(find.text('15 分钟'));
      await tester.pump();
      await tester.tap(find.text('阅读'));
      await tester.pump();

      final synced = Completer<void>();
      void onRecordsChanged() {
        if (recordsProvider.records.isNotEmpty && !synced.isCompleted) {
          synced.complete();
        }
      }
      recordsProvider.addListener(onRecordsChanged);

      await tester.tap(find.text('保存'));
      await tester.pump();
      for (var i = 0; i < 40 && !synced.isCompleted; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)),
        );
        await tester.pump();
      }
      recordsProvider.removeListener(onRecordsChanged);
      expect(synced.isCompleted, true);
      await tester.pumpAndSettle();

      expect(find.text('15m 0s'), findsOneWidget);
      expect(find.text('阅读'), findsAtLeastNWidgets(1));

      timerProvider.dispose();
      recordsProvider.dispose();
      themeProvider.dispose();
    },
  );

  test(
    'Performance: batch 1000 records derivation, O(1) getters, and stopwatch 1Hz throttling',
    () async {
      final base = DateTime.now();
      const tagPool = ['学习', '工作', '阅读', '运动', '拉伸'];
      final batch = List.generate(1000, (index) {
        final day = base.subtract(Duration(days: index % 30));
        return TimerRecord(
          startTime: day.subtract(const Duration(minutes: 25)),
          endTime: day,
          duration: 1500,
          tags: [tagPool[index % tagPool.length]],
          date: TimeFormatter.formatDate(day),
        );
      });
      await DatabaseService.instance.insertRecordsBatch(batch);

      final recordsProvider = RecordsProvider();
      final swRecords = Stopwatch()..start();
      await recordsProvider.loadAll();
      final tagsRef = recordsProvider.tagStats;
      final weekRef = recordsProvider.last7DaysStats;
      final entriesRef = recordsProvider.dailyStatsEntries;
      final filterRef = recordsProvider.availableFilterTags;
      for (var i = 0; i < 1000; i++) {
        expect(identical(recordsProvider.tagStats, tagsRef), true);
        expect(identical(recordsProvider.last7DaysStats, weekRef), true);
        expect(identical(recordsProvider.dailyStatsEntries, entriesRef), true);
        expect(identical(recordsProvider.availableFilterTags, filterRef), true);
      }
      swRecords.stop();
      expect(recordsProvider.records.length, 1000);
      expect(swRecords.elapsedMilliseconds, lessThan(2000));
      recordsProvider.dispose();

      // 验证正计时 1Hz 节流通知
      var clockNow = DateTime(2026, 12, 5, 11, 0, 0);
      final timerProvider = TimerProvider(clock: () => clockNow);
      timerProvider.startTimer();

      var notifyCount = 0;
      timerProvider.addListener(() => notifyCount++);

      for (final ms in [100, 300, 700, 950]) {
        clockNow = DateTime(2026, 12, 5, 11, 0, 0, ms);
        timerProvider.syncWithClock();
      }
      expect(notifyCount, 0);

      clockNow = DateTime(2026, 12, 5, 11, 0, 1);
      timerProvider.syncWithClock();
      expect(notifyCount, 1);
      timerProvider.dispose();

      // 验证 TimeFormatter 10,000 次零分配格式化性能
      final swFmt = Stopwatch()..start();
      for (var i = 0; i < 10000; i++) {
        TimeFormatter.formatDate(base);
        TimeFormatter.formatDateTime(base);
        TimeFormatter.formatDisplayDate('2026-12-05');
      }
      swFmt.stop();
      expect(swFmt.elapsedMilliseconds, lessThan(1000));
    },
  );

  testWidgets(
    'About tab in MyApp displays info, copies version, opens licenses, and tracks local data',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      String? copiedText;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copiedText = (call.arguments as Map)['text'] as String?;
        }
        return null;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null);
      });

      final now = DateTime.now();
      final today = DateFormat('yyyy-MM-dd').format(now);
      await tester.runAsync(() async {
        await DatabaseService.instance.database;
        await DatabaseService.instance.insertRecord(
          TimerRecord(
            startTime: now.subtract(const Duration(minutes: 5)),
            endTime: now,
            duration: 300,
            tags: ['关于测试'],
            date: today,
          ),
        );
      });

      await tester.pumpWidget(const MyApp());
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();

      await tester.tap(find.text('关于'));
      await tester.pumpAndSettle();

      expect(find.text('计时助手'), findsOneWidget);
      expect(find.text('v1.2.4'), findsOneWidget);
      expect(find.text('双模式计时'), findsOneWidget);
      expect(find.text('仅保存在本机'), findsOneWidget);
      expect(find.text('开源许可'), findsOneWidget);
      expect(find.text('1 条 · 1 天'), findsOneWidget);

      await tester.tap(find.text('版本'));
      await tester.pumpAndSettle();
      expect(copiedText, '计时助手 v1.2.4 (20261216)');
      expect(find.text('已复制版本信息'), findsOneWidget);

      await tester.ensureVisible(find.text('开源许可'));
      await tester.tap(find.text('开源许可'));
      await tester.pumpAndSettle();
      expect(find.byType(LicensePage), findsOneWidget);
    },
  );

  testWidgets(
    'AboutScreen renders cleanly in dark mode on narrow 360x780 viewport',
    (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final recordsProvider = RecordsProvider();
      await tester.runAsync(() => recordsProvider.loadAll());
      final themeProvider = ThemeProvider()..setThemeMode(ThemeMode.dark);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<ThemeProvider>.value(value: themeProvider),
            ChangeNotifierProvider<RecordsProvider>.value(
              value: recordsProvider,
            ),
          ],
          child: MaterialApp(
            theme: buildAppTheme(),
            darkTheme: buildDarkAppTheme(),
            themeMode: themeProvider.themeMode,
            home: const AboutScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('计时助手'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('暂无记录'), 200);
      expect(find.text('暂无记录'), findsOneWidget);
      expect(tester.takeException(), isNull);

      recordsProvider.dispose();
      themeProvider.dispose();
    },
  );

  test(
    'TimerProvider alarm rings on countdown completion, stops manually, and auto-stops after duration',
    () async {
      var now = DateTime(2026, 12, 6, 10, 0, 0);
      var playCount = 0;
      var stopCount = 0;
      final provider = TimerProvider(
        playCountdownAlert: () async => playCount++,
        stopCountdownAlert: () async => stopCount++,
        clock: () => now,
        alarmAutoStopDuration: const Duration(milliseconds: 60),
      );

      provider.setCountdownMode(true);
      provider.setCountdownDuration(1);
      provider.startTimer();

      now = now.add(const Duration(seconds: 2));
      provider.syncWithClock();
      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(playCount, 1);
      expect(provider.isAlarmRinging, true);

      // 手动点击停止
      await provider.stopAlarm();
      expect(provider.isAlarmRinging, false);
      expect(provider.alarmRemainingSeconds, 0);
      expect(stopCount, 1);

      // 再次触发试听，验证到时后自动停止
      await provider.previewAlarmSound();
      expect(playCount, 2);
      expect(provider.isAlarmRinging, true);

      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(provider.isAlarmRinging, false);
      expect(stopCount, 2);

      provider.dispose();
    },
  );

  test(
    'TimerProvider persists notification, Xiaomi island, and custom alarm sound preferences',
    () async {
      final provider1 = TimerProvider();
      provider1.setNotificationEnabled(false);
      provider1.setXiaomiIslandEnabled(false);
      provider1.setAlarmSound(
        uri: 'content://media/external/audio/media/42',
        name: '清晨铃声.mp3',
      );
      await Future<void>.delayed(const Duration(milliseconds: 30));
      provider1.dispose();

      final provider2 = TimerProvider();
      await provider2.loadPreferences();
      expect(provider2.notificationEnabled, false);
      expect(provider2.xiaomiIslandEnabled, false);
      expect(provider2.alarmSoundUri, 'content://media/external/audio/media/42');
      expect(provider2.alarmSoundName, '清晨铃声.mp3');

      provider2.resetAlarmSound();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(provider2.alarmSoundUri, isNull);
      expect(provider2.alarmSoundName, '系统默认闹钟');
      provider2.dispose();
    },
  );

  test(
    'TimerProvider syncs ongoing notification lifecycle and handles native notification actions',
    () async {
      final updates = <OngoingTimerNotificationState>[];
      var cancelOngoingCount = 0;
      var stopAlarmCount = 0;

      final provider = TimerProvider(
        onUpdateOngoingNotification: (state) async => updates.add(state),
        onCancelOngoingNotification: () async => cancelOngoingCount++,
        stopCountdownAlert: () async => stopAlarmCount++,
        alarmAutoStopDuration: const Duration(seconds: 10),
      );

      provider.setTags(['专注编码']);
      provider.startTimer();
      expect(updates.length, 1);
      expect(updates.last.isRunning, true);
      expect(updates.last.subtitle, '专注编码');
      expect(updates.last.xiaomiIslandEnabled, true);

      provider.handleNativeNotificationAction('pause');
      expect(provider.isRunning, false);
      expect(updates.length, 2);
      expect(updates.last.isRunning, false);

      provider.handleNativeNotificationAction('resume');
      expect(provider.isRunning, true);
      expect(updates.length, 3);
      expect(updates.last.isRunning, true);

      await provider.previewAlarmSound();
      expect(provider.isAlarmRinging, true);
      provider.handleNativeNotificationAction('stop_alarm');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(provider.isAlarmRinging, false);
      expect(stopAlarmCount, 1);

      provider.resetTimer();
      expect(cancelOngoingCount, greaterThanOrEqualTo(1));
      provider.dispose();
    },
  );

  testWidgets(
    'TimerScreen opens alert settings sheet and toggles notification / Xiaomi island',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final recordsProvider = RecordsProvider();
      await tester.runAsync(() => recordsProvider.loadAll());
      final themeProvider = ThemeProvider();
      final timerProvider = TimerProvider();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<ThemeProvider>.value(value: themeProvider),
            ChangeNotifierProvider<RecordsProvider>.value(
              value: recordsProvider,
            ),
            ChangeNotifierProvider<TimerProvider>.value(value: timerProvider),
          ],
          child: MaterialApp(
            theme: buildAppTheme(),
            home: const TimerScreen(),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('提醒与通知'), findsOneWidget);
      await tester.tap(find.text('提醒与通知'));
      await tester.pumpAndSettle();

      expect(find.text('系统通知栏'), findsOneWidget);
      expect(find.text('小米灵动岛'), findsOneWidget);
      expect(find.text('10 秒自动停止'), findsOneWidget);
      expect(find.text('系统默认闹钟'), findsAtLeastNWidgets(1));
      expect(find.text('系统铃声'), findsOneWidget);
      expect(find.text('本地音乐'), findsOneWidget);

      final switches = find.byType(Switch);
      expect(switches, findsNWidgets(2));
      await tester.tap(switches.at(1));
      await tester.pumpAndSettle();
      expect(timerProvider.xiaomiIslandEnabled, false);

      await tester.tap(switches.at(0));
      await tester.pumpAndSettle();
      expect(timerProvider.notificationEnabled, false);

      await tester.tap(find.text('完成'));
      await tester.pumpAndSettle();

      timerProvider.dispose();
      recordsProvider.dispose();
      themeProvider.dispose();
    },
  );

  testWidgets(
    'TimerScreen displays alarm ringing banner on countdown end and hides it when stopped',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      var now = DateTime(2026, 12, 6, 10, 0, 0);
      final recordsProvider = RecordsProvider();
      await tester.runAsync(() => recordsProvider.loadAll());
      final themeProvider = ThemeProvider();
      final timerProvider = TimerProvider(
        playCountdownAlert: () async {},
        stopCountdownAlert: () async {},
        clock: () => now,
      );

      timerProvider.setCountdownMode(true);
      timerProvider.setCountdownDuration(1);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<ThemeProvider>.value(value: themeProvider),
            ChangeNotifierProvider<RecordsProvider>.value(
              value: recordsProvider,
            ),
            ChangeNotifierProvider<TimerProvider>.value(value: timerProvider),
          ],
          child: MaterialApp(
            theme: buildAppTheme(),
            home: const TimerScreen(),
          ),
        ),
      );
      await tester.pump();

      await tester.runAsync(() async {
        final completed = timerProvider.countdownCompleted.first;
        timerProvider.startTimer();
        now = now.add(const Duration(seconds: 2));
        timerProvider.syncWithClock();
        await completed.timeout(const Duration(seconds: 5));
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.text('闹钟响铃中'), findsOneWidget);
      expect(find.text('10s 后自动停止'), findsOneWidget);
      expect(find.text('停止'), findsOneWidget);

      await tester.tap(find.text('停止'));
      await tester.pumpAndSettle();

      expect(find.text('闹钟响铃中'), findsNothing);
      expect(timerProvider.isAlarmRinging, false);

      timerProvider.dispose();
      recordsProvider.dispose();
      themeProvider.dispose();
    },
  );
}
