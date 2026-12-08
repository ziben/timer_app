import 'package:flutter/material.dart';

import '../../../core/design_system/app_feedback.dart';
import '../../../core/design_system/app_surfaces.dart';
import '../../../providers/records_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/time_formatter.dart';

/// 可点击交互的近 7 天趋势柱状图，支持显示选中日精准时长与每日目标虚线基准线。
class WeeklyTrendChart extends StatefulWidget {
  const WeeklyTrendChart({
    super.key,
    required this.points,
    required this.dailyGoalSeconds,
  });

  final List<DailyStatPoint> points;
  final int dailyGoalSeconds;

  @override
  State<WeeklyTrendChart> createState() => _WeeklyTrendChartState();
}

class _WeeklyTrendChartState extends State<WeeklyTrendChart> {
  int? _selectedIndex;

  String _weekdayLabel(String dateStr) {
    final date = DateTime.tryParse(dateStr);
    if (date == null) return dateStr;
    const labels = ['一', '二', '三', '四', '五', '六', '日'];
    return labels[date.weekday - 1];
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final points = widget.points;
    final maxBarSeconds = points.fold<int>(
      0,
      (max, item) => item.durationSeconds > max ? item.durationSeconds : max,
    );
    final effectiveMax = widget.dailyGoalSeconds > maxBarSeconds
        ? widget.dailyGoalSeconds
        : maxBarSeconds;
    final weeklyTotal = points.fold<int>(
      0,
      (sum, item) => sum + item.durationSeconds,
    );
    final selectedPoint = (_selectedIndex != null &&
            _selectedIndex! >= 0 &&
            _selectedIndex! < points.length)
        ? points[_selectedIndex!]
        : null;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: InstrumentCard(
        borderRadius: 24,
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  '近 7 天趋势',
                  style: TextStyle(
                    color: palette.ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Spacer(),
                Text(
                  selectedPoint != null
                      ? '${selectedPoint.date.substring(5)} · ${TimeFormatter.formatDurationCompactChinese(selectedPoint.durationSeconds)}'
                      : TimeFormatter.formatDurationCompactChinese(weeklyTotal),
                  style: TextStyle(
                    color: palette.accentStrong,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: 126,
              child: Stack(
                children: [
                  if (widget.dailyGoalSeconds > 0 && effectiveMax > 0)
                    Positioned.fill(
                      bottom: 24,
                      child: CustomPaint(
                        painter: _GoalLinePainter(
                          ratio: (widget.dailyGoalSeconds / effectiveMax)
                              .clamp(0.0, 1.0),
                          color: palette.success.withValues(alpha: 0.4),
                        ),
                      ),
                    ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: List.generate(points.length, (index) {
                      final point = points[index];
                      final isToday = index == points.length - 1;
                      final isSelected = _selectedIndex == index;
                      final goalReached = widget.dailyGoalSeconds > 0 &&
                          point.durationSeconds >= widget.dailyGoalSeconds;
                      final ratio = effectiveMax > 0
                          ? point.durationSeconds / effectiveMax
                          : 0.0;
                      final barHeight = point.durationSeconds > 0
                          ? (12 + ratio * 74).clamp(12.0, 86.0)
                          : 4.0;
                      final baseColor = point.durationSeconds == 0
                          ? palette.surfaceMuted
                          : goalReached
                              ? palette.success
                              : isToday
                                  ? palette.accent
                                  : palette.accent.withValues(alpha: 0.45);
                      final barColor = isSelected
                          ? (goalReached ? palette.success : palette.accentStrong)
                          : baseColor;

                      return Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            AppHaptics.selection();
                            setState(() {
                              _selectedIndex =
                                  _selectedIndex == index ? null : index;
                            });
                          },
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              if (goalReached)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 4),
                                  child: Container(
                                    width: 5,
                                    height: 5,
                                    decoration: BoxDecoration(
                                      color: palette.success,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                              Tooltip(
                                message:
                                    '${point.date} · ${TimeFormatter.formatDurationCompactChinese(point.durationSeconds)}',
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 220),
                                  curve: Curves.easeOutCubic,
                                  width: isSelected ? 22 : 18,
                                  height: barHeight,
                                  decoration: BoxDecoration(
                                    color: barColor,
                                    borderRadius: BorderRadius.circular(9),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                isToday ? '今天' : _weekdayLabel(point.date),
                                style: TextStyle(
                                  color: (isToday || isSelected)
                                      ? palette.accentStrong
                                      : palette.muted,
                                  fontSize: 12,
                                  fontWeight: (isToday || isSelected)
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GoalLinePainter extends CustomPainter {
  const _GoalLinePainter({
    required this.ratio,
    required this.color,
  });

  final double ratio;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final maxBarArea = 86.0;
    final y = size.height - (12 + ratio * (maxBarArea - 12));
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.2;

    const dashWidth = 4.0;
    const gapWidth = 4.0;
    var x = 0.0;
    while (x < size.width) {
      canvas.drawLine(
        Offset(x, y),
        Offset((x + dashWidth).clamp(0.0, size.width), y),
        paint,
      );
      x += dashWidth + gapWidth;
    }
  }

  @override
  bool shouldRepaint(covariant _GoalLinePainter oldDelegate) {
    return oldDelegate.ratio != ratio || oldDelegate.color != color;
  }
}
