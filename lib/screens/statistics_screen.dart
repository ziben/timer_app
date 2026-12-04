import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/records_provider.dart';
import '../theme/app_theme.dart';
import '../utils/time_formatter.dart';
import '../widgets/liquid_glass.dart';

class StatisticsScreen extends StatelessWidget {
  const StatisticsScreen({super.key});

  Future<void> _copyBackup(
    BuildContext context,
    RecordsProvider recordsProvider,
  ) async {
    HapticFeedback.selectionClick();
    final json = recordsProvider.exportRecordsAsJson();
    await Clipboard.setData(ClipboardData(text: json));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          behavior: SnackBarBehavior.floating,
          margin: EdgeInsets.fromLTRB(16, 0, 16, 104),
          content: Text('已复制全部记录的 JSON 备份'),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<RecordsProvider>(
      builder: (context, recordsProvider, _) {
        final dailyStats = recordsProvider.dailyStats;
        final totalDuration = dailyStats.values.fold<int>(
          0,
          (sum, duration) => sum + duration,
        );
        final last7Days = recordsProvider.last7DaysStats;
        final tagStats = recordsProvider.tagStats;
        final streakDays = recordsProvider.currentStreakDays;

        return Scaffold(
          backgroundColor: Colors.transparent,
          body: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: _buildTopBar(
                  context,
                  onRefresh: () {
                    HapticFeedback.selectionClick();
                    recordsProvider.loadStats();
                  },
                  onExport: dailyStats.isEmpty
                      ? null
                      : () => _copyBackup(context, recordsProvider),
                ),
              ),
              if (recordsProvider.isLoadingStats)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (recordsProvider.statsError != null)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _buildStateMessage(
                    context,
                    recordsProvider.statsError!,
                  ),
                )
              else if (dailyStats.isEmpty)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: _EmptyStats(),
                )
              else ...[
                SliverToBoxAdapter(
                  child: _buildOverview(
                    context,
                    totalDuration,
                    dailyStats.length,
                    streakDays,
                  ),
                ),
                SliverToBoxAdapter(
                  child: _buildWeeklyTrendCard(context, last7Days),
                ),
                if (tagStats.isNotEmpty)
                  SliverToBoxAdapter(
                    child: _buildTagDistributionCard(context, tagStats),
                  ),
                SliverToBoxAdapter(child: _buildSectionTitle(context)),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 120),
                  sliver: SliverList.builder(
                    itemCount: dailyStats.length,
                    itemBuilder: (context, index) {
                      final entry = dailyStats.entries.elementAt(index);
                      return _buildDailyRow(context, entry.key, entry.value);
                    },
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildTopBar(
    BuildContext context, {
    required VoidCallback onRefresh,
    required VoidCallback? onExport,
  }) {
    final palette = context.palette;

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: LiquidGlassSurface(
          borderRadius: BorderRadius.circular(26),
          padding: const EdgeInsets.fromLTRB(18, 9, 8, 9),
          semanticLabel: '统计工具栏',
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '统计',
                  style: TextStyle(
                    color: palette.ink,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (onExport != null) ...[
                GlassIconButton(
                  icon: Icons.copy_all_rounded,
                  tooltip: '复制 JSON 备份',
                  onPressed: onExport,
                ),
                const SizedBox(width: 6),
              ],
              GlassIconButton(
                icon: Icons.refresh_rounded,
                tooltip: '刷新统计',
                onPressed: onRefresh,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOverview(
    BuildContext context,
    int totalDuration,
    int dayCount,
    int streakDays,
  ) {
    final palette = context.palette;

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
        child: Row(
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
                    TimeFormatter.formatDurationCompactChinese(totalDuration),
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
                          fontFeatures: const [FontFeature.tabularFigures()],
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
                    ],
                  ),
                ],
              ),
            ),
            LiquidGlassSurface(
              borderRadius: BorderRadius.circular(20),
              tint: palette.accent,
              padding: const EdgeInsets.all(14),
              child: const Icon(
                Icons.insights_rounded,
                color: Colors.white,
                size: 28,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWeeklyTrendCard(
    BuildContext context,
    List<DailyStatPoint> points,
  ) {
    final palette = context.palette;
    final maxSeconds = points.fold<int>(
      0,
      (max, item) => item.durationSeconds > max ? item.durationSeconds : max,
    );
    final weeklyTotal = points.fold<int>(
      0,
      (sum, item) => sum + item.durationSeconds,
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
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
                  TimeFormatter.formatDurationCompactChinese(weeklyTotal),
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
              height: 112,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: List.generate(points.length, (index) {
                  final point = points[index];
                  final isToday = index == points.length - 1;
                  final ratio = maxSeconds > 0
                      ? point.durationSeconds / maxSeconds
                      : 0.0;
                  final barHeight = point.durationSeconds > 0
                      ? (12 + ratio * 72).clamp(12.0, 84.0)
                      : 4.0;
                  final barColor = point.durationSeconds == 0
                      ? palette.surfaceMuted
                      : isToday
                          ? palette.accent
                          : palette.accent.withValues(alpha: 0.45);

                  return Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Tooltip(
                          message:
                              '${point.date} · ${TimeFormatter.formatDurationCompactChinese(point.durationSeconds)}',
                          child: Container(
                            width: 18,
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
                            color: isToday
                                ? palette.accentStrong
                                : palette.muted,
                            fontSize: 12,
                            fontWeight:
                                isToday ? FontWeight.w800 : FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTagDistributionCard(
    BuildContext context,
    List<TagStatItem> tagStats,
  ) {
    final palette = context.palette;
    final topTags = tagStats.take(5).toList();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: palette.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '标签分布',
              style: TextStyle(
                color: palette.ink,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 14),
            ...topTags.map((item) {
              final percentText = '${(item.percentage * 100).round()}%';
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.tag,
                            style: TextStyle(
                              color: palette.ink,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          '${TimeFormatter.formatDurationCompactChinese(item.durationSeconds)} · $percentText',
                          style: TextStyle(
                            color: palette.muted,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: item.percentage.clamp(0.0, 1.0),
                        minHeight: 7,
                        backgroundColor: palette.surfaceMuted,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          item.tag == '未分类' ? palette.muted : palette.accent,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(BuildContext context) {
    final palette = context.palette;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      child: Text(
        '按天查看',
        style: TextStyle(
          color: palette.ink,
          fontSize: 20,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  Widget _buildDailyRow(BuildContext context, String date, int duration) {
    final palette = context.palette;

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
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: palette.accentSoft,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              Icons.calendar_today_rounded,
              color: palette.accentStrong,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  TimeFormatter.formatDisplayDateSimple(date),
                  style: TextStyle(
                    color: palette.ink,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  date,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                ),
              ],
            ),
          ),
          Text(
            TimeFormatter.formatDurationCompactChinese(duration),
            style: TextStyle(
              color: palette.accentStrong,
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStateMessage(BuildContext context, String message) {
    final palette = context.palette;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          message,
          style: TextStyle(
            color: palette.danger,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  String _weekdayLabel(String dateStr) {
    final date = DateTime.tryParse(dateStr);
    if (date == null) return dateStr;
    const labels = ['一', '二', '三', '四', '五', '六', '日'];
    return labels[date.weekday - 1];
  }
}

class _EmptyStats extends StatelessWidget {
  const _EmptyStats();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          '完成第一次计时后，这里会显示你的专注趋势。',
          style: TextStyle(color: palette.muted, fontSize: 15),
        ),
      ),
    );
  }
}
