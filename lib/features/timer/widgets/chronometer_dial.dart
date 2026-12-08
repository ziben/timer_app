import 'dart:ui' show PathMetric;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:provider/provider.dart';

import '../../../core/design_system/app_feedback.dart';
import '../../../core/design_system/app_surfaces.dart';
import '../../../providers/timer_provider.dart';
import '../../../theme/app_theme.dart';

/// 标志性精密计时表盘：
/// - 顶部精密刻度 + 顺时针进度弧 + 末端微光点
/// - 默认按 smoothProgressListenable 的整秒阶跃重绘；仅倒计时最后 1 分钟启用逐帧 Ticker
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
      child: Selector<
          TimerProvider,
          ({
            bool isCountdown,
            bool isBreakPhase,
            bool isRunning,
            bool hasStarted,
          })>(
        selector: (_, p) => (
          isCountdown: p.isCountdown,
          isBreakPhase: p.isBreakPhase,
          isRunning: p.isRunning,
          hasStarted: p.startTime != null,
        ),
        builder: (context, mode, child) {
          final accentColor = mode.isBreakPhase
              ? palette.warm
              : mode.isRunning
                  ? (mode.isCountdown ? palette.accent : palette.success)
                  : palette.accent;

          return CustomPaint(
            foregroundPainter: _ChronometerArcPainter(
              progressListenable: _liveProgress,
              active: mode.isCountdown || mode.hasStarted || mode.isRunning,
              accentColor: accentColor,
              tickColor: palette.line,
              trackColor: palette.surfaceMuted,
            ),
            child: child,
          );
        },
        child: InstrumentCard(
          borderRadius: 30,
          elevated: true,
          padding: const EdgeInsets.fromLTRB(22, 30, 22, 24),
          child: Column(
            children: [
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
                      color: palette.ink,
                      fontSize: 64,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -2.2,
                      height: 1.0,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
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

                  return Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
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
                            Text(
                              status,
                              style: TextStyle(
                                color: statusColor,
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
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
              const SizedBox(height: 24),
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
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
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

/// 精密表盘前景绘制器：外圈精密刻度 + 顺时针进度弧 + 末端微光点。
class _ChronometerArcPainter extends CustomPainter {
  _ChronometerArcPainter({
    required ValueNotifier<double> progressListenable,
    required this.active,
    required this.accentColor,
    required this.tickColor,
    required this.trackColor,
  })  : _progressListenable = progressListenable,
        super(repaint: progressListenable);

  final ValueNotifier<double> _progressListenable;
  final bool active;
  final Color accentColor;
  final Color tickColor;
  final Color trackColor;

  static Size? _cachedSize;
  static Path? _cachedPath;
  static PathMetric? _cachedMetric;

  static void _ensurePathCache(Size size) {
    if (_cachedSize == size && _cachedPath != null && _cachedMetric != null) {
      return;
    }
    const strokeWidth = 3.0;
    const radius = 30.0;
    const half = strokeWidth / 2;
    final rect = Rect.fromLTWH(
      half,
      half,
      size.width - strokeWidth,
      size.height - strokeWidth,
    );
    final r = radius.clamp(0.0, rect.shortestSide / 2);
    final midX = rect.left + rect.width / 2;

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
    _cachedPath = path;
    _cachedMetric = iterator.moveNext() ? iterator.current : null;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final progress = _progressListenable.value.clamp(0.0, 1.0);
    _drawTopTicks(canvas, size);
    if (!active && progress <= 0) {
      return;
    }

    _ensurePathCache(size);
    final path = _cachedPath;
    final metric = _cachedMetric;
    if (path == null) return;

    final trackPaint = Paint()
      ..color = trackColor.withValues(alpha: 0.65)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0;
    canvas.drawPath(path, trackPaint);

    if (metric == null || progress <= 0) return;

    final length = metric.length * progress;
    if (length <= 0) return;

    final progressPaint = Paint()
      ..color = accentColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round;

    canvas.drawPath(metric.extractPath(0, length), progressPaint);

    final tangent = metric.getTangentForOffset(length);
    if (tangent != null) {
      final dotPos = tangent.position;
      canvas.drawCircle(
        dotPos,
        5.5,
        Paint()..color = accentColor.withValues(alpha: 0.25),
      );
      canvas.drawCircle(
        dotPos,
        3.2,
        Paint()..color = accentColor,
      );
    }
  }

  void _drawTopTicks(Canvas canvas, Size size) {
    final centerX = size.width / 2;
    const count = 24;
    const spacing = 8.0;
    final startX = centerX - ((count - 1) * spacing) / 2;
    final majorPaint = Paint()
      ..color = tickColor
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    final minorPaint = Paint()
      ..color = tickColor.withValues(alpha: 0.6)
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.round;

    for (var i = 0; i < count; i++) {
      final x = startX + i * spacing;
      final isMajor = i % 4 == 0;
      final len = isMajor ? 7.0 : 4.0;
      canvas.drawLine(
        Offset(x, 12),
        Offset(x, 12 + len),
        isMajor ? majorPaint : minorPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ChronometerArcPainter oldDelegate) {
    return oldDelegate.active != active ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.tickColor != tickColor ||
        oldDelegate.trackColor != trackColor;
  }
}
