import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/design_system/app_surfaces.dart';
import '../../../providers/records_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/time_formatter.dart';

/// 今日目标进度条卡片，使用细粒度 Selector 订阅与平滑补间动画。
class DailyGoalCard extends StatelessWidget {
  const DailyGoalCard({
    super.key,
    required this.onTap,
  });

  final Future<void> Function(RecordsProvider recordsProvider) onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Selector<
        RecordsProvider,
        ({
          int goalMinutes,
          int todayTotal,
          double progress,
          bool reached,
        })>(
      selector: (_, p) => (
        goalMinutes: p.dailyGoalMinutes,
        todayTotal: p.todayTotalDuration,
        progress: p.todayGoalProgress,
        reached: p.isTodayGoalReached,
      ),
      builder: (context, data, _) {
        final recordsProvider = context.read<RecordsProvider>();
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
          child: InstrumentCard(
            borderRadius: 20,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            borderColor: data.reached
                ? palette.success.withValues(alpha: 0.45)
                : palette.line,
            onTap: () => onTap(recordsProvider),
            child: data.goalMinutes <= 0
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
                          if (data.reached) ...[
                            const SizedBox(width: 6),
                            Icon(
                              Icons.check_circle_rounded,
                              size: 17,
                              color: palette.success,
                            ),
                          ],
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${TimeFormatter.formatDurationCompactChinese(data.todayTotal)} / ${data.goalMinutes}分钟 · ${(data.progress * 100).round()}%',
                              textAlign: TextAlign.end,
                              style: TextStyle(
                                color: data.reached
                                    ? palette.success
                                    : palette.accentStrong,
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
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: TweenAnimationBuilder<double>(
                          tween: Tween<double>(end: data.progress),
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeOutCubic,
                          builder: (_, value, __) => LinearProgressIndicator(
                            value: value,
                            minHeight: 7,
                            backgroundColor: palette.surfaceMuted,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              data.reached ? palette.success : palette.accent,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        );
      },
    );
  }
}
