import 'dart:async';
import 'dart:ui' show PathMetric;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/timer_record.dart';
import '../providers/records_provider.dart';
import '../providers/theme_provider.dart';
import '../providers/timer_provider.dart';
import '../services/alert_service.dart';
import '../theme/app_theme.dart';
import '../utils/time_formatter.dart';
import '../widgets/liquid_glass.dart';

class TimerScreen extends StatefulWidget {
  const TimerScreen({super.key});

  @override
  State<TimerScreen> createState() => _TimerScreenState();
}

class _TimerScreenState extends State<TimerScreen>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  final TextEditingController _tagController = TextEditingController();
  StreamSubscription<bool>? _countdownSubscription;
  StreamSubscription<String>? _phaseSubscription;
  late final AnimationController _pulseController;
  TimerProvider? _timerProvider;

  bool _isAddingTag = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
      lowerBound: 0.45,
      upperBound: 1.0,
      value: 1.0,
    );
    _timerProvider = context.read<TimerProvider>();
    _timerProvider!.addListener(_checkRestoredSession);
    _countdownSubscription = _timerProvider!.countdownCompleted
        .listen(_handleCountdownCompleted);
    _phaseSubscription = _timerProvider!.phaseNotifications
        .listen(_handlePhaseNotification);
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
    _pulseController.dispose();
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
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              behavior: SnackBarBehavior.floating,
              margin: EdgeInsets.fromLTRB(16, 0, 16, 104),
              content: Text('已恢复上次未完成的计时'),
            ),
          );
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
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 104),
          content: Text(saved ? '倒计时结束，记录已保存' : '倒计时结束，记录保存失败'),
        ),
      );
  }

  void _handlePhaseNotification(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 104),
          content: Text(message),
        ),
      );
  }

  Future<void> _loadTodayRecords() async {
    HapticFeedback.selectionClick();
    await context.read<RecordsProvider>().loadTodayRecords();
  }

  void _addCustomTag(TimerProvider timerProvider) {
    final value = _tagController.text.trim();
    if (value.isNotEmpty) {
      HapticFeedback.selectionClick();
      timerProvider.addCustomTag(value);
    }
    _tagController.clear();
    setState(() => _isAddingTag = false);
  }

  Future<void> _confirmRemoveCustomTag(
    TimerProvider timerProvider,
    String tag,
  ) async {
    HapticFeedback.lightImpact();
    final palette = context.palette;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('移除常用标签'),
        content: Text('确定从常用标签中移除「$tag」吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(
              '移除',
              style: TextStyle(color: palette.danger),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      timerProvider.removeCustomTag(tag);
    }
  }

  Future<void> _stopTimer(TimerProvider timerProvider) async {
    HapticFeedback.lightImpact();
    final saved = await timerProvider.stopTimer();
    if (!mounted) return;
    if (!saved && timerProvider.errorMessage == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            behavior: SnackBarBehavior.floating,
            margin: EdgeInsets.fromLTRB(16, 0, 16, 104),
            content: Text('计时不足 1 秒，未保存记录'),
          ),
        );
    }
  }

  Future<void> _showDailyGoalSheet(RecordsProvider recordsProvider) async {
    HapticFeedback.selectionClick();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _DailyGoalSheet(recordsProvider: recordsProvider),
    );
  }

  Future<void> _showAlertSettingsSheet(TimerProvider timerProvider) async {
    HapticFeedback.selectionClick();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AlertSettingsSheet(timerProvider: timerProvider),
    );
  }

  void _syncPulseAnimation(bool isRunning, bool reduceMotion) {
    if (isRunning && !reduceMotion) {
      if (!_pulseController.isAnimating) {
        _pulseController.repeat(reverse: true);
      }
    } else {
      if (_pulseController.isAnimating) {
        _pulseController.stop();
      }
      if (_pulseController.value != 1.0) {
        _pulseController.value = 1.0;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(child: _buildTopBar()),
          SliverToBoxAdapter(child: _buildTimerContent()),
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
          SliverToBoxAdapter(child: _buildDailyGoalCard()),
          SliverToBoxAdapter(child: _buildRecordsHeader()),
          _buildRecordsList(),
          const SliverPadding(
            padding: EdgeInsets.only(bottom: 120),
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
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
        child: LiquidGlassSurface(
          borderRadius: BorderRadius.circular(26),
          padding: const EdgeInsets.fromLTRB(18, 9, 8, 9),
          semanticLabel: '计时器工具栏',
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '今天',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      dateLabel,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
              Selector<TimerProvider, bool>(
                selector: (_, p) => p.keepScreenOn,
                builder: (context, keepScreenOn, _) => GlassIconButton(
                  icon: keepScreenOn
                      ? Icons.wb_sunny_rounded
                      : Icons.wb_sunny_outlined,
                  tooltip: keepScreenOn ? '已开启屏幕常亮' : '屏幕常亮',
                  tint: keepScreenOn ? palette.warmSoft : null,
                  foregroundColor: keepScreenOn ? palette.ink : palette.muted,
                  onPressed: () {
                    HapticFeedback.selectionClick();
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
                  return GlassIconButton(
                    icon: icon,
                    tooltip: tooltip,
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      context.read<ThemeProvider>().cycleThemeMode();
                    },
                  );
                },
              ),
              const SizedBox(width: 6),
              GlassIconButton(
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

  Widget _buildTimerContent() {
    final palette = context.palette;
    final reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      child: Column(
        children: [
          Selector<
              TimerProvider,
              ({
                bool locked,
                bool isCountdown,
                int durationSeconds,
                bool pomodoroEnabled,
                int breakDurationSeconds,
                bool autoStartNextPhase,
              })>(
            selector: (_, p) => (
              locked: p.isRunning || p.startTime != null || p.isBreakPhase,
              isCountdown: p.isCountdown,
              durationSeconds: p.countdownDurationSeconds,
              pomodoroEnabled: p.pomodoroEnabled,
              breakDurationSeconds: p.breakDurationSeconds,
              autoStartNextPhase: p.autoStartNextPhase,
            ),
            builder: (context, state, _) {
              final duration = reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 240);
              return AnimatedSize(
                duration: duration,
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: state.locked
                    ? const SizedBox(width: double.infinity, height: 0)
                    : Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: AnimatedOpacity(
                          duration: duration,
                          opacity: state.locked ? 0 : 1,
                          child: _buildTimerModeControls(
                            context.read<TimerProvider>(),
                          ),
                        ),
                      ),
              );
            },
          ),
          _buildAlarmRingingBanner(reduceMotion),
          RepaintBoundary(
            child: Selector<TimerProvider,
                ({bool isCountdown, double progress, bool isBreakPhase})>(
              selector: (_, p) => (
                isCountdown: p.isCountdown,
                progress: p.countdownProgress,
                isBreakPhase: p.isBreakPhase,
              ),
              builder: (context, progressState, child) {
                return CustomPaint(
                  foregroundPainter: progressState.isCountdown
                      ? _RoundedBorderProgressPainter(
                          progress: progressState.progress,
                          color: progressState.isBreakPhase
                              ? palette.warm
                              : palette.accent,
                          trackColor: palette.line,
                          radius: 30,
                          strokeWidth: 3,
                        )
                      : null,
                  child: child,
                );
              },
              child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(22, 28, 22, 22),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: palette.line),
                boxShadow: [
                  BoxShadow(
                    color: palette.ink.withValues(alpha: 0.06),
                    blurRadius: 28,
                    offset: const Offset(0, 14),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Selector<TimerProvider,
                      ({String formattedTime, bool isCountdown})>(
                    selector: (_, p) => (
                      formattedTime: p.formattedTime,
                      isCountdown: p.isCountdown,
                    ),
                    builder: (_, data, __) => Text(
                      data.formattedTime,
                      semanticsLabel: data.isCountdown
                          ? '剩余 ${data.formattedTime}'
                          : '已计时 ${data.formattedTime}',
                      style: TextStyle(
                        color: palette.ink,
                        fontSize: 64,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -2,
                        height: 1,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Selector<
                      TimerProvider,
                      ({
                        bool isRunning,
                        bool hasStarted,
                        bool isBreakPhase,
                        bool pomodoroEnabled,
                        int cycles,
                      })>(
                    selector: (_, p) => (
                      isRunning: p.isRunning,
                      hasStarted: p.startTime != null,
                      isBreakPhase: p.isBreakPhase,
                      pomodoroEnabled: p.pomodoroEnabled,
                      cycles: p.completedPomodoroCycles,
                    ),
                    builder: (_, state, __) {
                      _syncPulseAnimation(state.isRunning, reduceMotion);
                      final String status;
                      final Color statusColor;
                      if (state.isBreakPhase) {
                        status = state.isRunning
                            ? '短休息'
                            : state.hasStarted
                                ? '休息已暂停'
                                : '准备休息';
                        statusColor = state.isRunning
                            ? palette.accent
                            : state.hasStarted
                                ? palette.warm
                                : palette.muted;
                      } else {
                        status = state.isRunning
                            ? (state.pomodoroEnabled
                                ? '专注 · 第 ${state.cycles + 1} 轮'
                                : '正在专注')
                            : state.hasStarted
                                ? '已暂停'
                                : '准备开始';
                        statusColor = state.isRunning
                            ? palette.success
                            : state.hasStarted
                                ? palette.warm
                                : palette.muted;
                      }

                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: statusColor.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AnimatedBuilder(
                              animation: _pulseController,
                              builder: (_, __) => Opacity(
                                opacity: state.isRunning
                                    ? _pulseController.value
                                    : 1.0,
                                child: Container(
                                  width: 7,
                                  height: 7,
                                  decoration: BoxDecoration(
                                    color: statusColor,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 7),
                            Text(
                              status,
                              style: TextStyle(
                                color: statusColor,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 24),
                  Selector<
                      TimerProvider,
                      ({
                        bool isRunning,
                        bool hasStarted,
                        bool hasElapsed,
                        bool isBreakPhase,
                        bool pomodoroEnabled,
                      })>(
                    selector: (_, p) => (
                      isRunning: p.isRunning,
                      hasStarted: p.startTime != null,
                      hasElapsed: p.elapsedSeconds > 0,
                      isBreakPhase: p.isBreakPhase,
                      pomodoroEnabled: p.pomodoroEnabled,
                    ),
                    builder: (context, _, __) =>
                        _buildControlButtons(context.read<TimerProvider>()),
                  ),
                ],
              ),
            ),
          ),
          ),
          const SizedBox(height: 18),
          Selector<TimerProvider,
              ({List<String> tags, List<String> customTags})>(
            selector: (_, p) => (
              tags: p.tags,
              customTags: p.customTags,
            ),
            builder: (context, _, __) =>
                _buildTagSection(context.read<TimerProvider>()),
          ),
        ],
      ),
    );
  }

  Widget _buildTimerModeControls(TimerProvider timerProvider) {
    final palette = context.palette;
    final locked = timerProvider.isRunning ||
        timerProvider.startTime != null ||
        timerProvider.isBreakPhase;
    final durations = <int>[1, 2, 5, 25];
    final breakDurations = <int>[3, 5, 10, 15];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      decoration: BoxDecoration(
        color: palette.surface.withValues(alpha: 0.82),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: palette.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '计时方式',
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const Spacer(),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment<bool>(
                    value: false,
                    label: Text('正计时'),
                    icon: Icon(Icons.timer_outlined, size: 16),
                  ),
                  ButtonSegment<bool>(
                    value: true,
                    label: Text('倒计时'),
                    icon: Icon(Icons.hourglass_bottom_rounded, size: 16),
                  ),
                ],
                selected: {timerProvider.isCountdown},
                onSelectionChanged: locked
                    ? null
                    : (selection) {
                        HapticFeedback.selectionClick();
                        timerProvider.setCountdownMode(selection.first);
                      },
                style: const ButtonStyle(
                  visualDensity: VisualDensity.compact,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ],
          ),
          if (timerProvider.isCountdown) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final minutes in durations)
                  ChoiceChip(
                    label: Text('$minutes 分钟'),
                    selected:
                        timerProvider.countdownDurationSeconds == minutes * 60,
                    onSelected: locked
                        ? null
                        : (_) {
                            HapticFeedback.selectionClick();
                            timerProvider.setCountdownDuration(minutes * 60);
                          },
                  ),
                OutlinedButton.icon(
                  onPressed: locked
                      ? null
                      : () {
                          HapticFeedback.selectionClick();
                          _showCountdownPicker(timerProvider);
                        },
                  icon: const Icon(Icons.tune_rounded, size: 17),
                  label: const Text('自定义时长'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    shape: const StadiumBorder(),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '当前时长 ${_formatCountdown(timerProvider.countdownDuration)}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
            ),
            const SizedBox(height: 10),
            Divider(height: 1, color: palette.line),
            const SizedBox(height: 8),
            Row(
              children: [
                Text(
                  '番茄循环',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                if (timerProvider.pomodoroEnabled) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: palette.accentSoft,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      '休息 ${timerProvider.breakDurationMinutes} 分钟',
                      style: TextStyle(
                        color: palette.accentStrong,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
                const Spacer(),
                Switch.adaptive(
                  value: timerProvider.pomodoroEnabled,
                  onChanged: locked
                      ? null
                      : (enabled) {
                          HapticFeedback.selectionClick();
                          timerProvider.setPomodoroEnabled(enabled);
                        },
                ),
              ],
            ),
            if (timerProvider.pomodoroEnabled) ...[
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  for (final minutes in breakDurations)
                    ChoiceChip(
                      label: Text('休 $minutes 分'),
                      selected: timerProvider.breakDurationMinutes == minutes,
                      onSelected: locked
                          ? null
                          : (_) {
                              HapticFeedback.selectionClick();
                              timerProvider.setBreakDurationMinutes(minutes);
                            },
                    ),
                  FilterChip(
                    label: const Text('自动衔接下一轮'),
                    selected: timerProvider.autoStartNextPhase,
                    onSelected: locked
                        ? null
                        : (checked) {
                            HapticFeedback.selectionClick();
                            timerProvider.setAutoStartNextPhase(checked);
                          },
                  ),
                ],
              ),
            ],
          ],
          const SizedBox(height: 10),
          Divider(height: 1, color: palette.line),
          const SizedBox(height: 4),
          Selector<TimerProvider, ({bool enabled, String soundName})>(
            selector: (_, p) => (
              enabled: p.notificationEnabled,
              soundName: p.alarmSoundName,
            ),
            builder: (context, alertInfo, _) {
              return InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: locked
                    ? null
                    : () => _showAlertSettingsSheet(timerProvider),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                  child: Row(
                    children: [
                      Icon(
                        alertInfo.enabled
                            ? Icons.notifications_active_outlined
                            : Icons.notifications_off_outlined,
                        size: 18,
                        color: alertInfo.enabled
                            ? palette.accentStrong
                            : palette.muted,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '提醒与通知',
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          alertInfo.soundName,
                          textAlign: TextAlign.end,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: palette.muted,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildAlarmRingingBanner(bool reduceMotion) {
    final palette = context.palette;

    return Selector<TimerProvider, ({bool isRinging, int remaining})>(
      selector: (_, p) => (
        isRinging: p.isAlarmRinging,
        remaining: p.alarmRemainingSeconds,
      ),
      builder: (context, alarmState, _) {
        final duration =
            reduceMotion ? Duration.zero : const Duration(milliseconds: 220);
        return AnimatedSize(
          duration: duration,
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: !alarmState.isRinging
              ? const SizedBox(width: double.infinity, height: 0)
              : Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                    decoration: BoxDecoration(
                      color: palette.dangerSoft,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: palette.danger.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.notifications_active_rounded,
                          color: palette.danger,
                          size: 22,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '闹钟响铃中',
                                style: TextStyle(
                                  color: palette.ink,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${alarmState.remaining}s 后自动停止',
                                style: TextStyle(
                                  color: palette.danger,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: () {
                            HapticFeedback.lightImpact();
                            context.read<TimerProvider>().stopAlarm();
                          },
                          style: FilledButton.styleFrom(
                            backgroundColor: palette.danger,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(0, 38),
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            shape: const StadiumBorder(),
                          ),
                          child: const Text(
                            '停止',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
        );
      },
    );
  }

  Future<void> _showCountdownPicker(TimerProvider timerProvider) async {
    var selectedDuration = timerProvider.countdownDuration;
    final result = await showModalBottomSheet<Duration>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: LiquidGlassSurface(
              borderRadius: BorderRadius.circular(30),
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 12),
              semanticLabel: '自定义倒计时',
              child: StatefulBuilder(
                builder: (context, setModalState) {
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Text(
                            '自定义倒计时',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const Spacer(),
                          TextButton(
                            onPressed: () =>
                                Navigator.of(context).pop(selectedDuration),
                            child: const Text('完成'),
                          ),
                        ],
                      ),
                      Text(
                        '上下滑动调整时、分、秒',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 190,
                        child: CupertinoTimerPicker(
                          mode: CupertinoTimerPickerMode.hms,
                          initialTimerDuration: selectedDuration,
                          onTimerDurationChanged: (duration) {
                            setModalState(() {
                              selectedDuration = duration;
                            });
                          },
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        );
      },
    );

    if (!mounted || result == null) return;
    timerProvider.setCountdownDurationParts(
      hours: result.inHours,
      minutes: result.inMinutes % 60,
      seconds: result.inSeconds % 60,
    );
  }

  String _formatCountdown(Duration duration) {
    final hours = duration.inHours.toString().padLeft(2, '0');
    final minutes = (duration.inMinutes % 60).toString().padLeft(2, '0');
    final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
    return '$hours:$minutes:$seconds';
  }

  Widget _buildControlButtons(TimerProvider timerProvider) {
    final palette = context.palette;
    final isBreak = timerProvider.isBreakPhase;
    final startAction = timerProvider.isRunning
        ? () {
            HapticFeedback.selectionClick();
            timerProvider.pauseTimer();
          }
        : timerProvider.startTime == null
            ? () {
                HapticFeedback.selectionClick();
                timerProvider.startTimer();
              }
            : () {
                HapticFeedback.selectionClick();
                timerProvider.resumeTimer();
              };
    final startLabel = timerProvider.isRunning
        ? '暂停'
        : timerProvider.startTime == null
            ? (isBreak ? '开始休息' : '开始计时')
            : (isBreak ? '继续休息' : '继续计时');
    final startIcon = timerProvider.isRunning
        ? Icons.pause_rounded
        : Icons.play_arrow_rounded;

    if (isBreak) {
      return Wrap(
        alignment: WrapAlignment.center,
        spacing: 10,
        runSpacing: 10,
        children: [
          GlassActionButton(
            label: startLabel,
            icon: startIcon,
            onPressed: startAction,
            tint:
                timerProvider.isRunning ? palette.warmSoft : palette.accentSoft,
            foregroundColor:
                timerProvider.isRunning ? palette.ink : palette.accentStrong,
            isPrimary: true,
          ),
          GlassActionButton(
            label: '跳过休息',
            icon: Icons.skip_next_rounded,
            onPressed: () {
              HapticFeedback.selectionClick();
              timerProvider.skipBreak();
            },
            tint: palette.accentSoft,
            foregroundColor: palette.accentStrong,
          ),
          GlassIconButton(
            icon: Icons.restart_alt_rounded,
            tooltip: '结束循环',
            onPressed: () {
              HapticFeedback.lightImpact();
              timerProvider.resetTimer();
              _tagController.clear();
            },
            tint: palette.surface,
          ),
        ],
      );
    }

    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 10,
      runSpacing: 10,
      children: [
        GlassActionButton(
          label: startLabel,
          icon: startIcon,
          onPressed: startAction,
          tint:
              timerProvider.isRunning ? palette.warmSoft : palette.accentSoft,
          foregroundColor:
              timerProvider.isRunning ? palette.ink : palette.accentStrong,
          isPrimary: true,
        ),
        GlassActionButton(
          label: '停止并保存',
          icon: Icons.stop_rounded,
          onPressed: timerProvider.startTime == null
              ? null
              : () => _stopTimer(timerProvider),
          tint: palette.dangerSoft,
          foregroundColor: palette.danger,
        ),
        GlassIconButton(
          icon: Icons.restart_alt_rounded,
          tooltip: '重置当前计时',
          onPressed:
              timerProvider.elapsedSeconds > 0 && !timerProvider.isRunning
                  ? () {
                      HapticFeedback.lightImpact();
                      timerProvider.resetTimer();
                      _tagController.clear();
                    }
                  : null,
          tint: palette.surface,
        ),
      ],
    );
  }

  Widget _buildTagSection(TimerProvider timerProvider) {
    final palette = context.palette;
    final unselectedAvailableTags = timerProvider.allAvailableTags
        .where((tag) => !timerProvider.tags.contains(tag))
        .toList();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: palette.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '这段时间做什么？',
                  style: TextStyle(
                    color: palette.ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                '可选',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
          if (timerProvider.tags.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: timerProvider.tags
                  .map(
                    (tag) => InputChip(
                      label: Text(tag),
                      onDeleted: () {
                        HapticFeedback.selectionClick();
                        final tags = List<String>.from(timerProvider.tags)
                          ..remove(tag);
                        timerProvider.setTags(tags);
                      },
                      backgroundColor: palette.accentSoft,
                      deleteIconColor: palette.accentStrong,
                      labelStyle: TextStyle(
                        color: palette.accentStrong,
                        fontWeight: FontWeight.w700,
                      ),
                      side: BorderSide.none,
                    ),
                  )
                  .toList(),
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ...unselectedAvailableTags.map((tag) {
                final isCustom = timerProvider.customTags.contains(tag);
                final chip = FilterChip(
                  label: Text(tag),
                  selected: false,
                  onSelected: (_) {
                    HapticFeedback.selectionClick();
                    timerProvider.setTags([...timerProvider.tags, tag]);
                  },
                  backgroundColor: palette.canvas,
                  side: BorderSide(color: palette.line),
                  labelStyle: TextStyle(
                    color: palette.muted,
                    fontWeight: FontWeight.w700,
                  ),
                );
                if (!isCustom) return chip;
                return GestureDetector(
                  onLongPress: () =>
                      _confirmRemoveCustomTag(timerProvider, tag),
                  child: chip,
                );
              }),
              if (_isAddingTag)
                SizedBox(
                  width: 170,
                  child: TextField(
                    controller: _tagController,
                    autofocus: true,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _addCustomTag(timerProvider),
                    decoration: InputDecoration(
                      hintText: '输入标签',
                      isDense: true,
                      suffixIcon: IconButton(
                        tooltip: '完成',
                        onPressed: () => _addCustomTag(timerProvider),
                        icon: const Icon(Icons.check_rounded),
                      ),
                    ),
                  ),
                )
              else
                GlassActionButton(
                  label: '自定义标签',
                  icon: Icons.add_rounded,
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    setState(() => _isAddingTag = true);
                  },
                  tint: palette.surface,
                  foregroundColor: palette.accentStrong,
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDailyGoalCard() {
    final palette = context.palette;

    return Consumer<RecordsProvider>(
      builder: (context, recordsProvider, _) {
        final goalMinutes = recordsProvider.dailyGoalMinutes;
        final todayTotal = recordsProvider.todayTotalDuration;
        final progress = recordsProvider.todayGoalProgress;
        final reached = recordsProvider.isTodayGoalReached;

        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
          child: InkWell(
            onTap: () => _showDailyGoalSheet(recordsProvider),
            borderRadius: BorderRadius.circular(20),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: reached
                      ? palette.success.withValues(alpha: 0.45)
                      : palette.line,
                ),
              ),
              child: goalMinutes <= 0
                  ? Row(
                      children: [
                        Icon(
                          Icons.flag_outlined,
                          size: 18,
                          color: palette.muted,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '设定每日专注目标',
                            style: TextStyle(
                              color: palette.ink,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          color: palette.muted,
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              '今日目标',
                              style: TextStyle(
                                color: palette.ink,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            if (reached) ...[
                              const SizedBox(width: 6),
                              Icon(
                                Icons.check_circle_rounded,
                                size: 17,
                                color: palette.success,
                              ),
                            ],
                            const Spacer(),
                            Text(
                              '${TimeFormatter.formatDurationCompactChinese(todayTotal)} / $goalMinutes分钟 · ${(progress * 100).round()}%',
                              style: TextStyle(
                                color: reached
                                    ? palette.success
                                    : palette.accentStrong,
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(99),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 7,
                            backgroundColor: palette.surfaceMuted,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              reached ? palette.success : palette.accent,
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        );
      },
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

  Widget _buildRecordsHeader() {
    final palette = context.palette;

    return Consumer<RecordsProvider>(
      builder: (context, recordsProvider, _) {
        final count = recordsProvider.todayRecords.length;
        final totalSeconds = recordsProvider.todayTotalDuration;
        final summary = totalSeconds > 0
            ? '$count 次 · ${TimeFormatter.formatDurationCompactChinese(totalSeconds)}'
            : '$count 次';

        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '今天的记录',
                  style: TextStyle(
                    color: palette.ink,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              if (!recordsProvider.isLoadingToday)
                Text(
                  summary,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildRecordsList() {
    final palette = context.palette;

    return Consumer<RecordsProvider>(
      builder: (context, recordsProvider, _) {
        if (recordsProvider.isLoadingToday) {
          return const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(28),
              child: Center(child: CircularProgressIndicator()),
            ),
          );
        }

        final todayRecords = recordsProvider.todayRecords;
        if (todayRecords.isEmpty) {
          return SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Text(
                '完成第一次计时后，记录会显示在这里。',
                style: TextStyle(
                  color: palette.muted,
                  fontSize: 15,
                ),
              ),
            ),
          );
        }

        return SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverList.builder(
            itemCount: todayRecords.length,
            itemBuilder: (context, index) {
              return _buildRecordCard(todayRecords[index]);
            },
          ),
        );
      },
    );
  }

  Widget _buildRecordCard(TimerRecord record) {
    final palette = context.palette;
    final durationColor =
        record.duration >= 15 ? palette.success : palette.warm;
    final durationBackground =
        record.duration >= 15 ? palette.successSoft : palette.warmSoft;
    final endTime = record.endTime == null
        ? '进行中'
        : TimeFormatter.formatTime(record.endTime!);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.line),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: palette.accentSoft,
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(
              Icons.timelapse_rounded,
              color: palette.accentStrong,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${TimeFormatter.formatTime(record.startTime)} — $endTime',
                  style: TextStyle(
                    color: palette.ink,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (record.tags != null && record.tags!.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Text(
                    record.tags!.join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: durationBackground,
              borderRadius: BorderRadius.circular(99),
            ),
            child: Text(
              record.formattedDuration,
              style: TextStyle(
                color: durationColor,
                fontWeight: FontWeight.w800,
                fontSize: 12,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DailyGoalSheet extends StatefulWidget {
  const _DailyGoalSheet({required this.recordsProvider});

  final RecordsProvider recordsProvider;

  @override
  State<_DailyGoalSheet> createState() => _DailyGoalSheetState();
}

class _DailyGoalSheetState extends State<_DailyGoalSheet> {
  late final TextEditingController _controller;
  late int _selectedMinutes;
  String? _errorText;

  static const _presetMinutes = <int>[30, 60, 90, 120, 180];

  @override
  void initState() {
    super.initState();
    _selectedMinutes = widget.recordsProvider.dailyGoalMinutes;
    _controller = TextEditingController(
      text: _selectedMinutes > 0 ? '$_selectedMinutes' : '',
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final parsed = int.tryParse(_controller.text.trim());
    if (parsed == null || parsed <= 0) {
      setState(() => _errorText = '请输入大于 0 的分钟数');
      return;
    }
    HapticFeedback.selectionClick();
    widget.recordsProvider.setDailyGoalMinutes(parsed);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: LiquidGlassSurface(
            borderRadius: BorderRadius.circular(30),
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            semanticLabel: '每日专注目标',
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        '每日专注目标',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          widget.recordsProvider.setDailyGoalMinutes(0);
                          Navigator.of(context).pop();
                        },
                        child: const Text('暂不设定'),
                      ),
                      TextButton(
                        onPressed: _save,
                        child: const Text('保存'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _presetMinutes.map((minutes) {
                      return ChoiceChip(
                        label: Text('$minutes 分钟'),
                        selected: _selectedMinutes == minutes,
                        onSelected: (_) {
                          HapticFeedback.selectionClick();
                          setState(() {
                            _selectedMinutes = minutes;
                            _controller.text = '$minutes';
                            _errorText = null;
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _controller,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _save(),
                    onChanged: (value) {
                      final parsed = int.tryParse(value.trim());
                      setState(() {
                        _selectedMinutes = parsed ?? 0;
                        _errorText = null;
                      });
                    },
                    decoration: const InputDecoration(
                      hintText: '自定义目标分钟数（例如 45）',
                      suffixText: '分钟',
                      isDense: true,
                    ),
                  ),
                  if (_errorText != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _errorText!,
                      style: TextStyle(
                        color: palette.danger,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AlertSettingsSheet extends StatefulWidget {
  const _AlertSettingsSheet({required this.timerProvider});

  final TimerProvider timerProvider;

  @override
  State<_AlertSettingsSheet> createState() => _AlertSettingsSheetState();
}

class _AlertSettingsSheetState extends State<_AlertSettingsSheet> {
  IslandSupportInfo? _islandSupport;
  String? _inlineError;
  bool _isPicking = false;

  @override
  void initState() {
    super.initState();
    _loadIslandSupport();
  }

  Future<void> _loadIslandSupport() async {
    final info = await AlertService.getDeviceIslandSupport();
    if (mounted) {
      setState(() => _islandSupport = info);
    }
  }

  Future<void> _pickRingtone() async {
    if (_isPicking) return;
    HapticFeedback.selectionClick();
    setState(() {
      _isPicking = true;
      _inlineError = null;
    });
    final res = await AlertService.pickSystemRingtone(
      currentUri: widget.timerProvider.alarmSoundUri,
    );
    if (!mounted) return;
    setState(() => _isPicking = false);
    if (res.errorMessage != null) {
      setState(() => _inlineError = res.errorMessage);
      return;
    }
    if (res.sound != null) {
      widget.timerProvider.setAlarmSound(
        uri: res.sound!.uri,
        name: res.sound!.name,
      );
    }
  }

  Future<void> _pickAudioFile() async {
    if (_isPicking) return;
    HapticFeedback.selectionClick();
    setState(() {
      _isPicking = true;
      _inlineError = null;
    });
    final res = await AlertService.pickAudioFile();
    if (!mounted) return;
    setState(() => _isPicking = false);
    if (res.errorMessage != null) {
      setState(() => _inlineError = res.errorMessage);
      return;
    }
    if (res.sound != null) {
      widget.timerProvider.setAlarmSound(
        uri: res.sound!.uri,
        name: res.sound!.name,
      );
    }
  }

  String _islandStatusLabel(IslandSupportInfo? info) {
    if (info == null) return '检测设备支持中';
    if (!info.isXiaomi) return '自动降级系统通知';
    return info.canShowFocus ? '澎湃 OS 已就绪' : '需系统焦点通知权限';
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: LiquidGlassSurface(
          borderRadius: BorderRadius.circular(30),
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          semanticLabel: '提醒与通知设置',
          child: AnimatedBuilder(
            animation: widget.timerProvider,
            builder: (context, _) {
              final provider = widget.timerProvider;
              final hasCustomSound = provider.alarmSoundUri != null;

              return SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          '提醒与通知',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const Spacer(),
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text('完成'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '系统通知栏',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        Switch.adaptive(
                          value: provider.notificationEnabled,
                          onChanged: (enabled) {
                            HapticFeedback.selectionClick();
                            provider.setNotificationEnabled(enabled);
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '小米灵动岛',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _islandStatusLabel(_islandSupport),
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        Switch.adaptive(
                          value: provider.xiaomiIslandEnabled,
                          onChanged: provider.notificationEnabled
                              ? (enabled) {
                                  HapticFeedback.selectionClick();
                                  provider.setXiaomiIslandEnabled(enabled);
                                }
                              : null,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Divider(height: 1, color: palette.line),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Text(
                          '结束闹钟',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: palette.accentSoft,
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            '10 秒自动停止',
                            style: TextStyle(
                              color: palette.accentStrong,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: palette.surface,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: palette.line),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.music_note_rounded,
                            size: 20,
                            color: palette.accentStrong,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              provider.alarmSoundName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: palette.ink,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          TextButton.icon(
                            onPressed: () {
                              HapticFeedback.selectionClick();
                              provider.previewAlarmSound();
                            },
                            icon: Icon(
                              provider.isAlarmRinging
                                  ? Icons.stop_rounded
                                  : Icons.play_arrow_rounded,
                              size: 18,
                              color: provider.isAlarmRinging
                                  ? palette.danger
                                  : palette.accentStrong,
                            ),
                            label: Text(
                              provider.isAlarmRinging ? '停止' : '试听',
                              style: TextStyle(
                                color: provider.isAlarmRinging
                                    ? palette.danger
                                    : palette.accentStrong,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _isPicking ? null : _pickRingtone,
                          icon: const Icon(Icons.notifications_rounded, size: 17),
                          label: const Text('系统铃声'),
                          style: OutlinedButton.styleFrom(
                            shape: const StadiumBorder(),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: _isPicking ? null : _pickAudioFile,
                          icon: const Icon(Icons.audio_file_rounded, size: 17),
                          label: const Text('本地音乐'),
                          style: OutlinedButton.styleFrom(
                            shape: const StadiumBorder(),
                          ),
                        ),
                        if (hasCustomSound)
                          TextButton(
                            onPressed: () {
                              HapticFeedback.selectionClick();
                              setState(() => _inlineError = null);
                              provider.resetAlarmSound();
                            },
                            child: const Text('恢复默认'),
                          ),
                      ],
                    ),
                    if (_inlineError != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _inlineError!,
                        style: TextStyle(
                          color: palette.danger,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _RoundedBorderProgressPainter extends CustomPainter {
  const _RoundedBorderProgressPainter({
    required this.progress,
    required this.color,
    required this.trackColor,
    required this.radius,
    required this.strokeWidth,
  });

  final double progress;
  final Color color;
  final Color trackColor;
  final double radius;
  final double strokeWidth;

  static Size? _cachedSize;
  static double? _cachedRadius;
  static double? _cachedStrokeWidth;
  static Path? _cachedPath;
  static PathMetric? _cachedMetric;

  static void _ensurePathCache(Size size, double radius, double strokeWidth) {
    if (_cachedSize == size &&
        _cachedRadius == radius &&
        _cachedStrokeWidth == strokeWidth &&
        _cachedPath != null &&
        _cachedMetric != null) {
      return;
    }

    final half = strokeWidth / 2;
    final rect = Rect.fromLTWH(
      half,
      half,
      size.width - strokeWidth,
      size.height - strokeWidth,
    );
    final r = radius.clamp(0.0, rect.shortestSide / 2);
    final midX = rect.left + rect.width / 2;

    // 从顶部正中顺时针绕圆角矩形一周，便于绘制自然进度弧线。
    final path = Path()
      ..moveTo(midX, rect.top)
      ..lineTo(rect.right - r, rect.top)
      ..quadraticBezierTo(rect.right, rect.top, rect.right, rect.top + r)
      ..lineTo(rect.right, rect.bottom - r)
      ..quadraticBezierTo(rect.right, rect.bottom, rect.right - r, rect.bottom)
      ..lineTo(rect.left + r, rect.bottom)
      ..quadraticBezierTo(rect.left, rect.bottom, rect.left, rect.bottom - r)
      ..lineTo(rect.left, rect.top + r)
      ..quadraticBezierTo(rect.left, rect.top, rect.left + r, rect.top)
      ..lineTo(midX, rect.top);

    final iterator = path.computeMetrics().iterator;
    _cachedSize = size;
    _cachedRadius = radius;
    _cachedStrokeWidth = strokeWidth;
    _cachedPath = path;
    _cachedMetric = iterator.moveNext() ? iterator.current : null;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;

    _ensurePathCache(size, radius, strokeWidth);
    final path = _cachedPath;
    final metric = _cachedMetric;
    if (path == null) return;

    final trackPaint = Paint()
      ..color = trackColor.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawPath(path, trackPaint);

    if (metric == null) return;
    final progressPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final length = metric.length * progress.clamp(0.0, 1.0);
    if (length > 0) {
      canvas.drawPath(metric.extractPath(0, length), progressPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _RoundedBorderProgressPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.color != color ||
        oldDelegate.trackColor != trackColor;
  }
}
