import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/design_system/app_feedback.dart';
import '../core/design_system/app_surfaces.dart';
import '../core/navigation/app_tab_controller.dart';
import '../features/statistics/widgets/activity_heatmap.dart';
import '../features/statistics/widgets/import_backup_sheet.dart';
import '../features/statistics/widgets/stats_hero_card.dart';
import '../features/statistics/widgets/tag_distribution_card.dart';
import '../features/statistics/widgets/weekly_trend_chart.dart';
import '../providers/records_provider.dart';
import '../theme/app_theme.dart';
import '../utils/time_formatter.dart';

class StatisticsScreen extends StatelessWidget {
  const StatisticsScreen({super.key});

  AppTabController? _readTabController(BuildContext context) {
    try {
      return context.read<AppTabController>();
    } catch (_) {
      return null;
    }
  }

  Future<void> _copyBackup(
    BuildContext context,
    RecordsProvider recordsProvider,
  ) async {
    AppHaptics.selection();
    final json = await recordsProvider.exportRecordsAsJsonAsync();
    await Clipboard.setData(ClipboardData(text: json));
    if (!context.mounted) return;
    AppFeedback.showToast(context, '已复制全部记录的 JSON 备份');
  }

  Future<void> _showImportBackupSheet(
    BuildContext context,
    RecordsProvider recordsProvider,
  ) async {
    AppHaptics.selection();
    final result = await showModalBottomSheet<ImportBackupResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ImportBackupSheet(recordsProvider: recordsProvider),
    );

    if (result == null || !context.mounted) return;

    final String message;
    if (result.importedCount > 0) {
      if (result.duplicateCount > 0 && result.skippedCount > 0) {
        message =
            '已导入 ${result.importedCount} 条记录（跳过 ${result.duplicateCount} 条重复、${result.skippedCount} 条无效）';
      } else if (result.duplicateCount > 0) {
        message =
            '已导入 ${result.importedCount} 条记录（跳过 ${result.duplicateCount} 条重复）';
      } else if (result.skippedCount > 0) {
        message =
            '已导入 ${result.importedCount} 条记录（跳过 ${result.skippedCount} 条无效）';
      } else {
        message = '已导入 ${result.importedCount} 条记录';
      }
    } else {
      final skippedPart =
          result.skippedCount > 0 ? '，${result.skippedCount} 条无效' : '';
      message = '未新增记录（${result.duplicateCount} 条已存在$skippedPart）';
    }

    AppFeedback.showToast(context, message);
  }

  @override
  Widget build(BuildContext context) {
    final tabController = _readTabController(context);

    return Selector<
        RecordsProvider,
        ({
          bool isLoading,
          String? error,
          Map<String, int> dailyStats,
          List<MapEntry<String, int>> dailyStatsEntries,
          List<DailyStatPoint> last7Days,
          List<TagStatItem> tagStats,
          List<HeatmapCell> heatmapCells,
          WeeklyComparison weeklyComparison,
          int totalDuration,
          int averageDailySeconds,
          int streakDays,
          int longestStreakDays,
          int dailyGoalMinutes,
          int dailyGoalSeconds,
          double todayGoalProgress,
          bool isTodayGoalReached,
        })>(
      selector: (_, p) => (
        isLoading: p.isLoadingStats,
        error: p.statsError,
        dailyStats: p.dailyStats,
        dailyStatsEntries: p.dailyStatsEntries,
        last7Days: p.last7DaysStats,
        tagStats: p.tagStats,
        heatmapCells: p.heatmapCells,
        weeklyComparison: p.weeklyComparison,
        totalDuration: p.totalDurationSeconds,
        averageDailySeconds: p.averageDailySeconds,
        streakDays: p.currentStreakDays,
        longestStreakDays: p.longestStreakDays,
        dailyGoalMinutes: p.dailyGoalMinutes,
        dailyGoalSeconds: p.dailyGoalSeconds,
        todayGoalProgress: p.todayGoalProgress,
        isTodayGoalReached: p.isTodayGoalReached,
      ),
      builder: (context, data, _) {
        final recordsProvider = context.read<RecordsProvider>();

        return Scaffold(
          backgroundColor: Colors.transparent,
          body: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: _buildTopBar(
                  context,
                  onImport: () =>
                      _showImportBackupSheet(context, recordsProvider),
                  onRefresh: () {
                    AppHaptics.selection();
                    recordsProvider.loadStats();
                  },
                  onExport: data.dailyStats.isEmpty
                      ? null
                      : () => _copyBackup(context, recordsProvider),
                ),
              ),
              if (data.isLoading)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (data.error != null)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _buildStateMessage(context, data.error!),
                )
              else if (data.dailyStats.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _EmptyStats(
                    onImport: () =>
                        _showImportBackupSheet(context, recordsProvider),
                  ),
                )
              else ...[
                SliverToBoxAdapter(
                  child: StatsHeroCard(
                    totalDuration: data.totalDuration,
                    dayCount: data.dailyStats.length,
                    streakDays: data.streakDays,
                    longestStreakDays: data.longestStreakDays,
                    averageDailySeconds: data.averageDailySeconds,
                    dailyGoalMinutes: data.dailyGoalMinutes,
                    todayGoalProgress: data.todayGoalProgress,
                    isTodayGoalReached: data.isTodayGoalReached,
                    weeklyComparison: data.weeklyComparison,
                  ),
                ),
                SliverToBoxAdapter(
                  child: WeeklyTrendChart(
                    points: data.last7Days,
                    dailyGoalSeconds: data.dailyGoalSeconds,
                  ),
                ),
                if (data.tagStats.isNotEmpty)
                  SliverToBoxAdapter(
                    child: TagDistributionCard(
                      tagStats: data.tagStats,
                      onTapTag: tabController == null
                          ? null
                          : (tag) => tabController.jumpToRecords(tag: tag),
                    ),
                  ),
                if (data.heatmapCells.length == 84)
                  SliverToBoxAdapter(
                    child: ActivityHeatmap(cells: data.heatmapCells),
                  ),
                SliverToBoxAdapter(child: _buildSectionTitle(context)),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    0,
                    16,
                    20 + MediaQuery.paddingOf(context).bottom,
                  ),
                  sliver: SliverList.builder(
                    itemCount: data.dailyStatsEntries.length,
                    itemBuilder: (context, index) {
                      final entry = data.dailyStatsEntries[index];
                      return _buildDailyRow(
                        context,
                        entry.key,
                        entry.value,
                        onTap: tabController == null
                            ? null
                            : () =>
                                tabController.jumpToRecords(date: entry.key),
                      );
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
    required VoidCallback onImport,
    required VoidCallback onRefresh,
    required VoidCallback? onExport,
  }) {
    final palette = context.palette;

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 16, 16),
        child: Semantics(
          container: true,
          label: '统计工具栏',
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '统计',
                  style: TextStyle(
                    color: palette.ink,
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              TactileIconButton(
                icon: Icons.download_rounded,
                tooltip: '导入 JSON 备份',
                onPressed: onImport,
              ),
              const SizedBox(width: 6),
              if (onExport != null) ...[
                TactileIconButton(
                  icon: Icons.copy_all_rounded,
                  tooltip: '复制 JSON 备份',
                  onPressed: onExport,
                ),
                const SizedBox(width: 6),
              ],
              TactileIconButton(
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

  Widget _buildDailyRow(
    BuildContext context,
    String date,
    int duration, {
    VoidCallback? onTap,
  }) {
    final palette = context.palette;

    return InstrumentCard(
      margin: const EdgeInsets.only(bottom: 10),
      borderRadius: 20,
      padding: const EdgeInsets.all(16),
      onTap: onTap == null
          ? null
          : () {
              AppHaptics.selection();
              onTap();
            },
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: palette.accentSoft,
              borderRadius: BorderRadius.circular(14),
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
          if (onTap != null) ...[
            const SizedBox(width: 4),
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: palette.muted,
            ),
          ],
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
}

class _EmptyStats extends StatelessWidget {
  const _EmptyStats({required this.onImport});

  final VoidCallback onImport;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.insights_rounded,
              size: 48,
              color: palette.muted.withValues(alpha: 0.6),
            ),
            const SizedBox(height: 12),
            Text(
              '完成第一次计时后，这里会显示你的专注趋势。',
              textAlign: TextAlign.center,
              style: TextStyle(color: palette.muted, fontSize: 15),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: onImport,
              icon: const Icon(Icons.download_rounded, size: 18),
              label: const Text('从 JSON 备份导入'),
              style: OutlinedButton.styleFrom(shape: const StadiumBorder()),
            ),
          ],
        ),
      ),
    );
  }
}
