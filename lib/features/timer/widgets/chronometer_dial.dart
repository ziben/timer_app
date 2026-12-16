import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:provider/provider.dart';

import '../../../core/design_system/app_feedback.dart';
import '../../../providers/timer_provider.dart';
import '../../../theme/app_theme.dart';

/// 表盘按秒刷新，倒计时最后一分钟按系统动效设置启用平滑进度。
class ChronometerDial extends StatefulWidget {
  const ChronometerDial({
    super.key,
    required this.controlsChild,
  });

  final Widget controlsChild;

  @override
  State<ChronometerDial> createState() => _ChronometerDialState();
}

class _ChronometerDialState extends State<ChronometerDial>
    with TickerProviderStateMixin {
  static const _smoothWindowMilliseconds = 60 * 1000;

  late final AnimationController _pulseController;
  Ticker? _dialTicker;
  final ValueNotifier<double> _liveProgress = ValueNotifier<double>(0.0);
  TimerProvider? _timerProvider;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
      lowerBound: 0.45,
      upperBound: 1.0,
      value: 1.0,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      _timerProvider = context.read<TimerProvider>();
      _liveProgress.value = _timerProvider!.smoothProgressListenable.value;
      _timerProvider!.smoothProgressListenable.addListener(_onSmoothTick);
      _timerProvider!.addListener(_syncTimers);
    }
    _syncTimers();
  }

  @override
  void dispose() {
    _timerProvider?.smoothProgressListenable.removeListener(_onSmoothTick);
    _timerProvider?.removeListener(_syncTimers);
    _dialTicker?.dispose();
    _pulseController.dispose();
    _liveProgress.dispose();
    super.dispose();
  }

  void _onSmoothTick() {
    final provider = _timerProvider;
    if (provider == null || (_dialTicker?.isActive ?? false)) return;
    _liveProgress.value = provider.smoothProgressListenable.value;
  }

  bool _inSmoothWindow(TimerProvider provider) {
    if (!provider.isCountdown) return false;
    final remaining = provider.countdownDuration.inMilliseconds -
        provider.currentElapsedMilliseconds;
    return remaining > 0 && remaining <= _smoothWindowMilliseconds;
  }

  void _syncTimers() {
    final provider = _timerProvider;
    if (provider == null || !mounted) return;
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final running = provider.isRunning;

    if (running && !reduceMotion) {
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

    if (running && !reduceMotion && _inSmoothWindow(provider)) {
      _dialTicker ??= createTicker((_) {
        _liveProgress.value = provider.computeDialProgress();
      });
      if (!_dialTicker!.isActive) {
        _dialTicker!.start();
      }
    } else {
      _dialTicker?.stop();
      _liveProgress.value = provider.smoothProgressListenable.value;
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return RepaintBoundary(
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFF344980),
              palette.overviewBg,
              const Color(0xFF123B47),
            ],
            stops: const [0, 0.6, 1],
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Selector<
                  TimerProvider,
                  ({
                    bool isRunning,
                    bool hasStarted,
                    bool isBreakPhase,
                    bool pomodoroEnabled,
                    int cycles,
                    bool isCountdown,
                  })>(
                selector: (_, p) => (
                  isRunning: p.isRunning,
                  hasStarted: p.startTime != null,
                  isBreakPhase: p.isBreakPhase,
                  pomodoroEnabled: p.pomodoroEnabled,
                  cycles: p.completedPomodoroCycles,
                  isCountdown: p.isCountdown,
                ),
                builder: (context, state, __) {
                  final String status;
                  final statusColor = state.isRunning
                      ? AppColors.dialAccent
                      : state.hasStarted
                          ? const Color(0xFFFFD597)
                          : const Color(0xFFD5DDF8);
                  if (state.isBreakPhase) {
                    status = state.isRunning
                        ? '短休息'
                        : state.hasStarted
                            ? '休息已暂停'
                            : '准备休息';
                  } else {
                    status = state.isRunning
                        ? (state.pomodoroEnabled
                            ? '专注 · 第 ${state.cycles + 1} 轮'
                            : '正在专注')
                        : state.hasStarted
                            ? '已暂停'
                            : '准备开始';
                  }

                  return Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: statusColor.withValues(alpha: 0.13),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            RepaintBoundary(
                              child: FadeTransition(
                                opacity: state.isRunning
                                    ? _pulseController
                                    : kAlwaysCompleteAnimation,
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
                            Flexible(
                              child: Text(
                                status,
                                style: TextStyle(
                                  color: statusColor,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (state.isCountdown && state.hasStarted) ...[
                        _QuickExtendPill(
                          label: '+1分',
                          onTap: () {
                            AppHaptics.selection();
                            context
                                .read<TimerProvider>()
                                .addCountdownMinutes(1);
                          },
                        ),
                        _QuickExtendPill(
                          label: '+5分',
                          onTap: () {
                            AppHaptics.selection();
                            context
                                .read<TimerProvider>()
                                .addCountdownMinutes(5);
                          },
                        ),
                      ],
                    ],
                  );
                },
              ),
              const SizedBox(height: 12),
              Selector<TimerProvider,
                  ({String formattedTime, bool isCountdown})>(
                selector: (_, p) => (
                  formattedTime: p.formattedTime,
                  isCountdown: p.isCountdown,
                ),
                builder: (_, data, __) => FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    data.formattedTime,
                    semanticsLabel: data.isCountdown
                        ? '剩余 ${data.formattedTime}'
                        : '已计时 ${data.formattedTime}',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 68,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -1.6,
                      height: 1.0,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              RepaintBoundary(
                child: CustomPaint(
                  size: const Size.fromHeight(22),
                  painter: _ProgressScale(_liveProgress),
                ),
              ),
              const SizedBox(height: 18),
              widget.controlsChild,
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickExtendPill extends StatelessWidget {
  const _QuickExtendPill({
    required this.label,
    required this.onTap,
  });

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Material(
      color: palette.surfaceMuted,
      borderRadius: BorderRadius.circular(99),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(99),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          child: Text(
            label,
            style: TextStyle(
              color: palette.accentStrong,
              fontSize: 12,
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }
}

/// 正计时每分钟走完 60 格，倒计时按设定时长推进。
class _ProgressScale extends CustomPainter {
  _ProgressScale(this.progress) : super(repaint: progress);

  final ValueNotifier<double> progress;

  @override
  void paint(Canvas canvas, Size size) {
    final position = progress.value.clamp(0.0, 1.0) * size.width;
    final tick = Paint()..strokeCap = StrokeCap.round;
    for (var i = 0; i <= 60; i++) {
      final x = size.width * i / 60;
      final major = i % 5 == 0;
      final height = major ? 14.0 : 6.0;
      tick
        ..strokeWidth = major ? 2 : 1.5
        ..color = x <= position
            ? AppColors.dialAccent
            : (major ? Colors.white70 : Colors.white30);
      canvas.drawLine(
          Offset(x, size.height - height), Offset(x, size.height), tick);
    }
    canvas.drawCircle(
        Offset(position, 1), 3, Paint()..color = AppColors.dialAccent);
  }

  @override
  bool shouldRepaint(_ProgressScale oldDelegate) =>
      progress != oldDelegate.progress;
}
