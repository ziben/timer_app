import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/design_system/app_feedback.dart';
import '../core/design_system/app_surfaces.dart';
import '../features/timer/widgets/alarm_banner.dart';
import '../features/timer/widgets/chronometer_dial.dart';
import '../features/timer/widgets/daily_goal_card.dart';
import '../features/timer/widgets/tag_selector_card.dart';
import '../features/timer/widgets/timer_controls_bar.dart';
import '../features/timer/widgets/timer_mode_strip.dart';
import '../features/timer/widgets/timer_sheets.dart';
import '../features/timer/widgets/today_records_section.dart';
import '../providers/records_provider.dart';
import '../providers/theme_provider.dart';
import '../providers/timer_provider.dart';
import '../services/alert_service.dart';
import '../theme/app_theme.dart';
import '../utils/time_formatter.dart';

class TimerScreen extends StatefulWidget {
  const TimerScreen({super.key});

  @override
  State<TimerScreen> createState() => _TimerScreenState();
}

class _TimerScreenState extends State<TimerScreen> with WidgetsBindingObserver {
  final TextEditingController _tagController = TextEditingController();
  StreamSubscription<bool>? _countdownSubscription;
  StreamSubscription<String>? _phaseSubscription;
  TimerProvider? _timerProvider;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _timerProvider = context.read<TimerProvider>();
    _timerProvider!.addListener(_checkRestoredSession);
    _countdownSubscription =
        _timerProvider!.countdownCompleted.listen(_handleCountdownCompleted);
    _phaseSubscription =
        _timerProvider!.phaseNotifications.listen(_handlePhaseNotification);
    AlertService.setNativeEventHandlers(
      onNotificationAction: (action) {
        if (mounted) {
          _timerProvider?.handleNativeNotificationAction(action);
        }
      },
      onAlarmStateChanged: (isRinging, remainingSeconds) {
        if (mounted) {
          _timerProvider?.handleNativeAlarmStateChanged(
            isRinging,
            remainingSeconds,
          );
        }
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkRestoredSession();
      _timerProvider?.syncAlarmStateFromNative();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    AlertService.setNativeEventHandlers();
    _timerProvider?.removeListener(_checkRestoredSession);
    _countdownSubscription?.cancel();
    _phaseSubscription?.cancel();
    _tagController.dispose();
    super.dispose();
  }

  void _checkRestoredSession() {
    if (!mounted) return;
    final provider = _timerProvider;
    if (provider == null) return;
    if (provider.consumeRestoredFlag()) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        AppFeedback.showToast(context, '已恢复上次未完成的计时');
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      final provider = context.read<TimerProvider>();
      provider.syncWithClock();
      unawaited(provider.syncAlarmStateFromNative());
    }
  }

  Future<void> _handleCountdownCompleted(bool saved) async {
    if (!mounted) return;
    if (saved && (_timerProvider?.pomodoroEnabled ?? false)) {
      return;
    }
    AppFeedback.showToast(
      context,
      saved ? '倒计时结束，记录已保存' : '倒计时结束，记录保存失败',
      isError: !saved,
    );
  }

  void _handlePhaseNotification(String message) {
    if (!mounted) return;
    AppFeedback.showToast(context, message);
  }

  Future<void> _loadTodayRecords() async {
    AppHaptics.selection();
    await context.read<RecordsProvider>().loadTodayRecords();
  }

  Future<void> _stopTimer(TimerProvider timerProvider) async {
    AppHaptics.light();
    final saved = await timerProvider.stopTimer();
    if (!mounted) return;
    if (!saved && timerProvider.errorMessage == null) {
      AppFeedback.showToast(context, '计时不足 1 秒，未保存记录');
    }
  }

  Future<void> _showCountdownPicker(TimerProvider timerProvider) async {
    final result = await showModalBottomSheet<Duration>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CountdownPickerSheet(
        initialDuration: timerProvider.countdownDuration,
      ),
    );

    if (!mounted || result == null) return;
    timerProvider.setCountdownDurationParts(
      hours: result.inHours,
      minutes: result.inMinutes % 60,
      seconds: result.inSeconds % 60,
    );
  }

  Future<void> _showDailyGoalSheet(RecordsProvider recordsProvider) async {
    AppHaptics.selection();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DailyGoalSheet(recordsProvider: recordsProvider),
    );
  }

  Future<void> _showAlertSettingsSheet(TimerProvider timerProvider) async {
    AppHaptics.selection();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AlertSettingsSheet(timerProvider: timerProvider),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(child: _buildTopBar()),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
              child: Column(
                children: [
                  TimerModeStrip(
                    onPickCustomDuration: _showCountdownPicker,
                    onOpenAlertSettings: _showAlertSettingsSheet,
                  ),
                  AlarmBanner(reduceMotion: reduceMotion),
                  ChronometerDial(
                    controlsChild: TimerControlsBar(
                      onStopPressed: _stopTimer,
                      onResetPressed: () => _tagController.clear(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TagSelectorCard(tagController: _tagController),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Selector<TimerProvider, String?>(
              selector: (_, p) => p.errorMessage,
              builder: (context, error, _) {
                if (error == null) return const SizedBox.shrink();
                return _buildErrorMessage(
                  error,
                  () => context.read<TimerProvider>().clearError(),
                );
              },
            ),
          ),
          SliverToBoxAdapter(
            child: Selector<RecordsProvider, String?>(
              selector: (_, p) => p.todayError,
              builder: (context, error, _) {
                if (error == null) return const SizedBox.shrink();
                return _buildErrorMessage(
                  error,
                  () => context.read<RecordsProvider>().clearTodayError(),
                );
              },
            ),
          ),
          SliverToBoxAdapter(
            child: DailyGoalCard(onTap: _showDailyGoalSheet),
          ),
          const SliverToBoxAdapter(child: TodayRecordsHeader()),
          const TodayRecordsSliverList(),
          SliverPadding(
            padding: EdgeInsets.only(
              bottom: 20 + MediaQuery.paddingOf(context).bottom,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar() {
    final palette = context.palette;
    final dateLabel = TimeFormatter.formatHeaderDate(DateTime.now());

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 16, 4),
        child: Semantics(
          container: true,
          label: '计时器工具栏',
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '今天',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 2),
                    Wrap(
                      spacing: 4,
                      children: [
                        for (final part in dateLabel.split(' '))
                          Text(part,
                              style: Theme.of(context).textTheme.bodyMedium),
                      ],
                    ),
                  ],
                ),
              ),
              Selector<TimerProvider, bool>(
                selector: (_, p) => p.keepScreenOn,
                builder: (context, keepScreenOn, _) => TactileIconButton(
                  icon: keepScreenOn
                      ? Icons.wb_sunny_rounded
                      : Icons.wb_sunny_outlined,
                  tooltip: keepScreenOn ? '已开启屏幕常亮' : '屏幕常亮',
                  backgroundColor: keepScreenOn ? palette.warmSoft : null,
                  foregroundColor: keepScreenOn ? palette.warm : palette.muted,
                  onPressed: () {
                    AppHaptics.selection();
                    context
                        .read<TimerProvider>()
                        .setKeepScreenOn(!keepScreenOn);
                  },
                ),
              ),
              const SizedBox(width: 6),
              Selector<ThemeProvider, ThemeMode>(
                selector: (_, p) => p.themeMode,
                builder: (context, mode, _) {
                  final (icon, tooltip) = switch (mode) {
                    ThemeMode.system => (
                        Icons.brightness_auto_rounded,
                        '主题：跟随系统',
                      ),
                    ThemeMode.light => (
                        Icons.light_mode_rounded,
                        '主题：浅色',
                      ),
                    ThemeMode.dark => (
                        Icons.dark_mode_rounded,
                        '主题：深色',
                      ),
                  };
                  return TactileIconButton(
                    icon: icon,
                    tooltip: tooltip,
                    onPressed: () {
                      AppHaptics.selection();
                      context.read<ThemeProvider>().cycleThemeMode();
                    },
                  );
                },
              ),
              const SizedBox(width: 6),
              TactileIconButton(
                icon: Icons.refresh_rounded,
                tooltip: '刷新今日记录',
                onPressed: _loadTodayRecords,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildErrorMessage(String message, VoidCallback onDismiss) {
    final palette = context.palette;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: palette.dangerSoft,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: palette.danger.withValues(alpha: 0.25)),
        ),
        child: Row(
          children: [
            Icon(Icons.error_outline_rounded, color: palette.danger),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: TextStyle(
                  color: palette.danger,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            IconButton(
              tooltip: '关闭提示',
              onPressed: onDismiss,
              icon: Icon(Icons.close_rounded, color: palette.danger),
            ),
          ],
        ),
      ),
    );
  }
}
