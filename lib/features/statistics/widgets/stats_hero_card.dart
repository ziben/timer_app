import 'package:flutter/material.dart';

import '../../../core/design_system/app_surfaces.dart';
import '../../../providers/records_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/time_formatter.dart';

/// 统计总览深色精密仪表卡：累计专注 + 连续天数 + 今日目标 + 三栏精简指标条。
class StatsHeroCard extends StatelessWidget {
  const StatsHeroCard({
    super.key,
    required this.totalDuration,
    required this.dayCount,
    required this.streakDays,
    required this.longestStreakDays,
    required this.averageDailySeconds,
    required this.dailyGoalMinutes,
    required this.todayGoalProgress,
    required this.isTodayGoalReached,
    required this.weeklyComparison,
  });

  final int totalDuration;
  final int dayCount;
  final int streakDays;
  final int longestStreakDays;
  final int averageDailySeconds;
  final int dailyGoalMinutes;
  final double todayGoalProgress;
  final bool isTodayGoalReached;
  final WeeklyComparison weeklyComparison;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final delta = weeklyComparison.deltaRatio;
    final String weekTrendLabel;
    if (delta == null) {
      weekTrendLabel = weeklyComparison.thisWeekSeconds > 0 ? '本周新开' : '—';
    } else {
      final pct = (delta * 100).round();
      weekTrendLabel = pct >= 0 ? '+$pct%' : '$pct%';
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: palette.overviewBg,
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: palette.ink.withValues(alpha: 0.16),
              blurRadius: 26,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '累计专注',
                        style: TextStyle(
                          color: palette.overviewMuted,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        TimeFormatter.formatDurationCompactChinese(
                          totalDuration,
                        ),
                        style: TextStyle(
                          color: palette.overviewFg,
                          fontSize: 32,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.8,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            '覆盖 $dayCount 天',
                            style: TextStyle(
                              color: palette.overviewMuted,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          if (streakDays > 0)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: palette.warm.withValues(alpha: 0.22),
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                '连续 $streakDays 天',
                                style: TextStyle(
                                  color: palette.warm,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          if (dailyGoalMinutes > 0)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: isTodayGoalReached
                                    ? palette.success.withValues(alpha: 0.22)
                                    : Colors.white.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                '今日目标 ${(todayGoalProgress * 100).round()}%',
                                style: TextStyle(
                                  color: isTodayGoalReached
                                      ? palette.success
                                      : palette.overviewFg,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                TactileIconButton(
                  icon: Icons.insights_rounded,
                  onPressed: null,
                  backgroundColor: palette.accent,
                  foregroundColor: Colors.white,
                  size: 48,
                ),
              ],
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _MetricColumn(
                      label: '日均专注',
                      value: TimeFormatter.formatDurationCompactChinese(
                        averageDailySeconds,
                      ),
                      fg: palette.overviewFg,
                      muted: palette.overviewMuted,
                    ),
                  ),
                  _VerticalHairline(color: Colors.white.withValues(alpha: 0.14)),
                  Expanded(
                    child: _MetricColumn(
                      label: '最长连续',
                      value: '$longestStreakDays 天',
                      fg: palette.overviewFg,
                      muted: palette.overviewMuted,
                    ),
                  ),
                  _VerticalHairline(color: Colors.white.withValues(alpha: 0.14)),
                  Expanded(
                    child: _MetricColumn(
                      label: '周环比',
                      value: weekTrendLabel,
                      fg: delta != null && delta >= 0
                          ? palette.success
                          : palette.overviewFg,
                      muted: palette.overviewMuted,
                    ),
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

class _MetricColumn extends StatelessWidget {
  const _MetricColumn({
    required this.label,
    required this.value,
    required this.fg,
    required this.muted,
  });

  final String label;
  final String value;
  final Color fg;
  final Color muted;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          label,
          style: TextStyle(
            color: muted,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: fg,
            fontSize: 14,
            fontWeight: FontWeight.w800,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _VerticalHairline extends StatelessWidget {
  const _VerticalHairline({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(width: 1, height: 26, color: color);
  }
}
