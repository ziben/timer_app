import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:timer_app/main.dart';
import 'package:timer_app/models/timer_record.dart';
import 'package:timer_app/providers/timer_provider.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  SharedPreferences.setMockInitialValues({});

  testWidgets('Timer app smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.pump();

    expect(find.text('00:00:00'), findsOneWidget);
    expect(find.text('开始计时'), findsOneWidget);
  });

  testWidgets('Timer provider test', (WidgetTester tester) async {
    final timerProvider = TimerProvider();

    // Test initial state
    expect(timerProvider.isRunning, false);
    expect(timerProvider.elapsedSeconds, 0);
    expect(timerProvider.formattedTime, '00:00:00');

    // Test tags setting
    timerProvider.setTags(['测试任务']);
    expect(timerProvider.tags, ['测试任务']);

    // Test timer start
    timerProvider.startTimer();
    expect(timerProvider.isRunning, true);
    expect(timerProvider.startTime, isNotNull);

    // Test timer pause
    timerProvider.pauseTimer();
    expect(timerProvider.isRunning, false);

    // Test timer reset
    timerProvider.resetTimer();
    expect(timerProvider.isRunning, false);
    expect(timerProvider.elapsedSeconds, 0);
    expect(timerProvider.tags, isEmpty);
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
}
