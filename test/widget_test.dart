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
import 'package:timer_app/providers/timer_provider.dart';
import 'package:timer_app/screens/records_screen.dart';
import 'package:timer_app/screens/statistics_screen.dart';
import 'package:timer_app/services/database_service.dart';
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
      tester.view.physicalSize = const Size(800, 1400);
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
          child: const MaterialApp(
            home: Scaffold(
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

      expect(find.text('深度工作'), findsOneWidget);
      expect(find.text('2分0秒'), findsNWidgets(2));
      expect(find.text('覆盖 1 天'), findsOneWidget);

      final deleted = await tester.runAsync(
        () => recordsProvider.deleteRecord(insertedId),
      );
      expect(deleted, true);
      await tester.pump();

      expect(find.text('暂无计时记录'), findsOneWidget);
      expect(find.text('完成第一次计时后，这里会显示你的专注趋势。'), findsOneWidget);

      recordsProvider.dispose();
    },
  );

  test('TimeFormatter.formatDurationCompactChinese formats durations', () {
    expect(TimeFormatter.formatDurationCompactChinese(45), '45秒');
    expect(TimeFormatter.formatDurationCompactChinese(125), '2分5秒');
    expect(TimeFormatter.formatDurationCompactChinese(3665), '1小时1分');
  });
}
