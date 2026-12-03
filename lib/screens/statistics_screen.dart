import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../services/database_service.dart';
import '../theme/app_theme.dart';
import '../widgets/liquid_glass.dart';

class StatisticsScreen extends StatefulWidget {
  const StatisticsScreen({super.key});

  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen> {
  final DatabaseService _databaseService = DatabaseService.instance;
  Map<String, int> _dailyStats = {};
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final stats = await _databaseService.getDailyStats();
      if (!mounted) return;
      setState(() {
        _dailyStats = stats;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = '统计数据加载失败，请稍后重试。';
        _isLoading = false;
      });
      debugPrint('加载统计失败: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final totalDuration = _dailyStats.values.fold<int>(
      0,
      (sum, duration) => sum + duration,
    );

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(child: _buildTopBar()),
          if (_isLoading)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_errorMessage != null)
            SliverFillRemaining(
              hasScrollBody: false,
              child: _buildStateMessage(_errorMessage!),
            )
          else if (_dailyStats.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: _EmptyStats(),
            )
          else ...[
            SliverToBoxAdapter(child: _buildOverview(totalDuration)),
            SliverToBoxAdapter(child: _buildSectionTitle()),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 120),
              sliver: SliverList.builder(
                itemCount: _dailyStats.length,
                itemBuilder: (context, index) {
                  final entry = _dailyStats.entries.elementAt(index);
                  return _buildDailyRow(entry.key, entry.value);
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTopBar() {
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
              const Expanded(
                child: Text(
                  '统计',
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              GlassIconButton(
                icon: Icons.refresh_rounded,
                tooltip: '刷新统计',
                onPressed: _loadStats,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOverview(int totalDuration) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: AppColors.ink,
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: AppColors.ink.withValues(alpha: 0.18),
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
                  const Text(
                    '累计专注',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    _formatDuration(totalDuration),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 32,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.8,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '覆盖 ${_dailyStats.length} 天',
                    style: const TextStyle(color: Colors.white60),
                  ),
                ],
              ),
            ),
            LiquidGlassSurface(
              borderRadius: BorderRadius.circular(20),
              tint: AppColors.accent,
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

  Widget _buildSectionTitle() {
    return const Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 12),
      child: Text(
        '按天查看',
        style: TextStyle(
          color: AppColors.ink,
          fontSize: 20,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  Widget _buildDailyRow(String date, int duration) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.accentSoft,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(
              Icons.calendar_today_rounded,
              color: AppColors.accentStrong,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _formatDate(date),
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(date, style: Theme.of(context).textTheme.bodyMedium),
              ],
            ),
          ),
          Text(
            _formatDuration(duration),
            style: const TextStyle(
              color: AppColors.accentStrong,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStateMessage(String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          message,
          style: const TextStyle(
            color: AppColors.danger,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  String _formatDuration(int seconds) {
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    final secs = seconds % 60;
    if (hours > 0) return '$hours小时$minutes分';
    if (minutes > 0) return '$minutes分$secs秒';
    return '$secs秒';
  }

  String _formatDate(String dateStr) {
    try {
      return DateFormat(
        'MM月dd日 EEEE',
        'zh_CN',
      ).format(DateTime.parse(dateStr));
    } catch (_) {
      return dateStr;
    }
  }
}

class _EmptyStats extends StatelessWidget {
  const _EmptyStats();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Text(
          '完成第一次计时后，这里会显示你的专注趋势。',
          style: TextStyle(color: AppColors.muted, fontSize: 15),
        ),
      ),
    );
  }
}
