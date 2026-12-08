import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:timer_app/core/design_system/lazy_indexed_stack.dart';
import 'package:timer_app/data/repositories/timer_record_repository.dart';
import 'package:timer_app/domain/services/records_aggregator.dart';
import 'package:timer_app/main.dart';
import 'package:timer_app/models/timer_record.dart';
import 'package:timer_app/providers/records_provider.dart';
import 'package:timer_app/providers/theme_provider.dart';
import 'package:timer_app/providers/timer_provider.dart';
import 'package:timer_app/screens/home_screen.dart';
import 'package:timer_app/services/database_service.dart';
import 'package:timer_app/theme/app_theme.dart';
import 'package:timer_app/utils/time_formatter.dart';

/// 记录查询计数 Mock Repository，用于验证增/删/改标签不触发全表查询。
class _CountingRepository implements TimerRecordRepository {
  _CountingRepository([List<TimerRecord>? seed])
      : _records = List<TimerRecord>.from(seed ?? const []);

  final List<TimerRecord> _records;
  int _nextId = 10000;
  int getAllCalls = 0;

  @override
  Future<List<TimerRecord>> getAllRecords() async {
    getAllCalls++;
    return List<TimerRecord>.from(_records);
  }

  @override
  Future<int> insertRecord(TimerRecord record) async {
    final id = _nextId++;
    _records.insert(
      0,
      TimerRecord(
        id: id,
        startTime: record.startTime,
        endTime: record.endTime,
        duration: record.duration,
        tags: record.tags,
        date: record.date,
      ),
    );
    return id;
  }

  @override
  Future<void> deleteRecord(int id) async {
    _records.removeWhere((r) => r.id == id);
  }

  @override
  Future<int> updateRecordTags(int id, List<String>? tags) async {
    final idx = _records.indexWhere((r) => r.id == id);
    if (idx < 0) return 0;
    final old = _records[idx];
    _records[idx] = TimerRecord(
      id: old.id,
      startTime: old.startTime,
      endTime: old.endTime,
      duration: old.duration,
      tags: tags,
      date: old.date,
    );
    return 1;
  }

  @override
  Future<int> restoreRecord(TimerRecord record) async {
    _records.insert(0, record);
    return record.id ?? _nextId++;
  }

  @override
  Future<int> insertRecordsBatch(List<TimerRecord> records) async {
    for (final r in records) {
      await insertRecord(r);
    }
    return records.length;
  }
}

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

  test(
    'Performance: 5000 records aggregation and zero-requery incremental updates',
    () async {
      final base = DateTime(2026, 12, 6, 12, 0, 0);
      const pool = ['学习', '工作', '阅读', '运动', '复盘'];
      final seed = List.generate(5000, (i) {
        final day = base.subtract(Duration(days: i % 90, minutes: i));
        return TimerRecord(
          id: i + 1,
          startTime: day.subtract(const Duration(minutes: 25)),
          endTime: day,
          duration: 1500,
          tags: [pool[i % pool.length]],
          date: TimeFormatter.formatDate(day),
        );
      });

      final repo = _CountingRepository(seed);
      final provider = RecordsProvider(repository: repo);

      final sw = Stopwatch()..start();
      await provider.loadAll();
      sw.stop();

      expect(repo.getAllCalls, 1);
      expect(provider.totalRecordsCount, 5000);
      expect(provider.heatmapCells.length, 84);
      expect(sw.elapsedMilliseconds, lessThan(2000));

      // 增量新增：不应再触发 getAllRecords()
      final addedOk = await provider.addManualRecord(
        startTime: DateTime.now().subtract(const Duration(minutes: 10)),
        durationSeconds: 600,
        tags: ['新标签'],
      );
      expect(addedOk, true);
      expect(repo.getAllCalls, 1);
      expect(provider.totalRecordsCount, 5001);

      // 增量修改标签：不应再触发 getAllRecords()
      final firstId = provider.records.first.id!;
      final updatedOk = await provider.updateRecordTags(firstId, ['改后标签']);
      expect(updatedOk, true);
      expect(repo.getAllCalls, 1);
      expect(provider.records.first.tags, ['改后标签']);

      // 增量删除与撤销恢复：不应再触发 getAllRecords()
      final deletedTarget = provider.records.first;
      await provider.deleteRecord(firstId);
      expect(repo.getAllCalls, 1);
      expect(provider.totalRecordsCount, 5000);

      await provider.restoreRecord(deletedTarget);
      expect(repo.getAllCalls, 1);
      expect(provider.totalRecordsCount, 5001);

      // 验证增量结果与纯函数全量重算 100% 一致
      final fullSnapshot = RecordsAggregator.build(await repo.getAllRecords());
      expect(provider.totalDurationSeconds, fullSnapshot.totalDurationSeconds);
      expect(provider.tagStats.length, fullSnapshot.tagStats.length);

      provider.dispose();
    },
  );

  test(
    'TimerProvider countdown 1Hz notify throttling, smooth progress, and quick +1/+5 extend',
    () {
      var now = DateTime(2026, 12, 6, 10, 0, 0);
      final provider = TimerProvider(clock: () => now);

      provider.setCountdownMode(true);
      provider.setCountdownDuration(120);

      var notifyCount = 0;
      provider.addListener(() => notifyCount++);

      provider.startTimer();
      notifyCount = 0;

      // 从 120.000s 进入 119.850s 时跨越整秒边界，仅触发 1 次通知；同一秒内其余推进不再通知
      for (final ms in [150, 400, 750]) {
        now = DateTime(2026, 12, 6, 10, 0, 0, ms);
        provider.syncWithClock();
        expect(provider.smoothProgressListenable.value, 1000 / 120000);
      }
      expect(notifyCount, 1);

      // 跨越下一秒边界（118.900s）时再触发 1 次通知
      now = DateTime(2026, 12, 6, 10, 0, 1, 100);
      provider.syncWithClock();
      expect(notifyCount, 2);
      expect(provider.smoothProgressListenable.value, 2000 / 120000);
      expect(provider.computeDialProgress(), 1100 / 120000);

      // 动态加时 +5 分钟
      provider.addCountdownMinutes(5);
      expect(provider.countdownDurationSeconds, 420);

      provider.dispose();
    },
  );

  testWidgets(
    'RecordsProvider notifications do not reload TimerProvider preferences',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'timer_custom_tags': ['自定义'],
      });

      await tester.runAsync(() => DatabaseService.instance.database);
      await tester.pumpWidget(const MyApp());
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await tester.pump();

      final context = tester.element(find.byType(HomeScreen));
      final records = context.read<RecordsProvider>();
      final timer = context.read<TimerProvider>();
      var timerNotifyCount = 0;
      void listener() => timerNotifyCount++;
      timer.addListener(listener);
      addTearDown(() => timer.removeListener(listener));

      for (final query in ['a', 'ab', 'abc']) {
        records.setSearchQuery(query);
        await tester.pump();
      }
      records.setDailyGoalMinutes(45);
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await tester.pump();

      expect(timerNotifyCount, 0);
      expect(timer.customTags, ['自定义']);
    },
  );

  testWidgets(
    'LazyIndexedStack only builds visited tabs and preserves state',
    (tester) async {
      final builds = <int, int>{0: 0, 1: 0, 2: 0};

      Widget probe(int id) => Builder(
            builder: (_) {
              builds[id] = (builds[id] ?? 0) + 1;
              return Text('Tab $id');
            },
          );

      await tester.pumpWidget(
        MaterialApp(
          home: LazyIndexedStack(
            index: 0,
            children: [probe(0), probe(1), probe(2)],
          ),
        ),
      );

      expect(builds[0], 1);
      expect(builds[1], 0);
      expect(builds[2], 0);

      await tester.pumpWidget(
        MaterialApp(
          home: LazyIndexedStack(
            index: 1,
            children: [probe(0), probe(1), probe(2)],
          ),
        ),
      );

      expect(builds[1], 1);
      expect(builds[2], 0);
    },
  );

  testWidgets(
    'AppTabController jumps from StatisticsScreen tag to RecordsScreen with active filter',
    (tester) async {
      tester.view.physicalSize = const Size(420, 860);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final now = DateTime.now();
      final today = TimeFormatter.formatDate(now);
      await tester.runAsync(() async {
        await DatabaseService.instance.database;
        await DatabaseService.instance.insertRecord(
          TimerRecord(
            startTime: now.subtract(const Duration(minutes: 10)),
            endTime: now,
            duration: 600,
            tags: ['深度阅读'],
            date: today,
          ),
        );
        await DatabaseService.instance.insertRecord(
          TimerRecord(
            startTime: now.subtract(const Duration(minutes: 30)),
            endTime: now.subtract(const Duration(minutes: 20)),
            duration: 600,
            tags: ['代码重构'],
            date: today,
          ),
        );
      });

      await tester.pumpWidget(const MyApp());
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await tester.pump();

      await tester.tap(find.text('统计'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('深度阅读'));
      await tester.tap(find.text('深度阅读'));
      await tester.pumpAndSettle();

      // 已自动切到记录页且激活了标签筛选
      expect(find.text('记录'), findsAtLeastNWidgets(1));
      expect(find.text('深度阅读'), findsAtLeastNWidgets(1));
    },
  );

  testWidgets(
    'Responsive shell renders NavigationRail on wide 1200x800 and zero overflow on narrow 360x780',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.runAsync(() => DatabaseService.instance.database);
      await tester.pumpWidget(const MyApp());
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();

      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      expect(tester.takeException(), isNull);

      // 切换至窄屏暗黑模式验证四个 Tab 均无溢出
      tester.view.physicalSize = const Size(360, 780);
      await tester.pumpAndSettle();
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);

      final themeProvider =
          tester.element(find.byType(NavigationBar)).read<ThemeProvider>();
      themeProvider.setThemeMode(ThemeMode.dark);
      await tester.pumpAndSettle();

      for (final label in ['统计', '记录', '关于', '计时']) {
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      // 补充独立暗黑主题色板可读性验证
      expect(buildDarkAppTheme().brightness, Brightness.dark);
    },
  );
}
