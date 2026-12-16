import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../constants/app_constants.dart';
import '../../core/design_system/app_feedback.dart';
import '../../core/design_system/app_surfaces.dart';
import '../../providers/records_provider.dart';
import '../../providers/theme_provider.dart';
import '../../theme/app_theme.dart';
import 'widgets/update_dialog.dart';

class AboutView extends StatelessWidget {
  const AboutView({super.key});

  ThemeProvider? _tryWatchThemeProvider(BuildContext context) {
    try {
      return context.watch<ThemeProvider>();
    } catch (_) {
      return null;
    }
  }

  Future<void> _copyVersion(BuildContext context) async {
    AppHaptics.selection();
    await Clipboard.setData(
      ClipboardData(
          text: '${AppConstants.appName} ${AppConstants.fullVersion}'),
    );
    if (!context.mounted) return;
    AppFeedback.showToast(context, '已复制版本信息');
  }

  void _openLicensePage(BuildContext context) {
    AppHaptics.selection();
    final palette = context.palette;
    showLicensePage(
      context: context,
      applicationName: AppConstants.appName,
      applicationVersion: AppConstants.fullVersion,
      applicationIcon: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: palette.accent,
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Icon(
            Icons.timer_rounded,
            color: Colors.white,
            size: 32,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = _tryWatchThemeProvider(context);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(child: _buildTopBar(context)),
          SliverToBoxAdapter(child: _buildHeroCard(context)),
          SliverToBoxAdapter(child: _buildFeatureGrid(context)),
          if (themeProvider != null)
            SliverToBoxAdapter(
              child: _buildAppearanceCard(context, themeProvider),
            ),
          SliverToBoxAdapter(child: _buildInfoCard(context)),
          const SliverPadding(
            padding: EdgeInsets.only(bottom: 20),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar(BuildContext context) {
    final palette = context.palette;

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 16, 16),
        child: Semantics(
          container: true,
          label: '关于工具栏',
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                '关于',
                style: TextStyle(
                  color: palette.ink,
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeroCard(BuildContext context) {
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
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: palette.accent,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Icon(
                Icons.timer_rounded,
                color: Colors.white,
                size: 30,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        AppConstants.appName,
                        style: TextStyle(
                          color: palette.overviewFg,
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: palette.accent.withValues(alpha: 0.28),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          'v${AppConstants.appVersion}',
                          style: TextStyle(
                            color: palette.overviewFg,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    AppConstants.appTagline,
                    style: TextStyle(
                      color: palette.overviewMuted,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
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

  Widget _buildFeatureGrid(BuildContext context) {
    final palette = context.palette;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        children: [
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _FeatureCard(
                    icon: Icons.timer_outlined,
                    iconBg: palette.accentSoft,
                    iconColor: palette.accentStrong,
                    title: '双模式计时',
                    subtitle: '正倒计时与番茄循环',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _FeatureCard(
                    icon: Icons.insights_rounded,
                    iconBg: palette.successSoft,
                    iconColor: palette.success,
                    title: '专注洞察',
                    subtitle: '目标、趋势与标签分布',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _FeatureCard(
                    icon: Icons.storage_rounded,
                    iconBg: palette.warmSoft,
                    iconColor: palette.warm,
                    title: '本地优先',
                    subtitle: 'SQLite 离线持久保存',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _FeatureCard(
                    icon: Icons.sync_alt_rounded,
                    iconBg: palette.surfaceMuted,
                    iconColor: palette.ink,
                    title: '数据可控',
                    subtitle: '支持 JSON 备份与导入',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAppearanceCard(
    BuildContext context,
    ThemeProvider themeProvider,
  ) {
    final palette = context.palette;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: InstrumentCard(
        borderRadius: 24,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '外观模式',
              style: TextStyle(
                color: palette.ink,
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<ThemeMode>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(
                    value: ThemeMode.system,
                    label: Text('跟随系统'),
                  ),
                  ButtonSegment(
                    value: ThemeMode.light,
                    label: Text('浅色'),
                  ),
                  ButtonSegment(
                    value: ThemeMode.dark,
                    label: Text('深色'),
                  ),
                ],
                selected: {themeProvider.themeMode},
                onSelectionChanged: (selection) {
                  AppHaptics.selection();
                  themeProvider.setThemeMode(selection.first);
                },
                style: const ButtonStyle(
                  padding: WidgetStatePropertyAll(
                      EdgeInsets.symmetric(horizontal: 4)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoCard(BuildContext context) {
    final palette = context.palette;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
      child: InstrumentCard(
        borderRadius: 24,
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            _InfoRow(
              icon: Icons.tag_rounded,
              title: '版本',
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      AppConstants.fullVersion,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.muted,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    Icons.copy_rounded,
                    size: 16,
                    color: palette.muted,
                  ),
                ],
              ),
              onTap: () => _copyVersion(context),
            ),
            Divider(height: 1, indent: 56, color: palette.line),
            const _UpdateRow(),
            Divider(height: 1, indent: 56, color: palette.line),
            _InfoRow(
              icon: Icons.folder_outlined,
              title: '本地数据',
              trailing:
                  Selector<RecordsProvider, ({int totalCount, int dayCount})>(
                selector: (_, p) => (
                  totalCount: p.totalRecordsCount,
                  dayCount: p.dailyStats.length,
                ),
                builder: (_, data, __) {
                  final label = data.totalCount == 0
                      ? '暂无记录'
                      : '${data.totalCount} 条 · ${data.dayCount} 天';
                  return Text(
                    label,
                    style: TextStyle(
                      color: palette.muted,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  );
                },
              ),
            ),
            Divider(height: 1, indent: 56, color: palette.line),
            _InfoRow(
              icon: Icons.shield_outlined,
              title: '数据存储',
              trailing: Text(
                '仅保存在本机',
                style: TextStyle(
                  color: palette.muted,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Divider(height: 1, indent: 56, color: palette.line),
            _InfoRow(
              icon: Icons.description_outlined,
              title: '开源许可',
              trailing: Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: palette.muted,
              ),
              onTap: () => _openLicensePage(context),
            ),
          ],
        ),
      ),
    );
  }
}

class _UpdateRow extends StatefulWidget {
  const _UpdateRow();

  @override
  State<_UpdateRow> createState() => _UpdateRowState();
}

class _UpdateRowState extends State<_UpdateRow> {
  bool _busy = false;

  void _setBusy(bool value) {
    if (mounted) setState(() => _busy = value);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return _InfoRow(
      icon: Icons.system_update_rounded,
      title: '检查更新',
      trailing: _busy
          ? SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                color: palette.accentStrong,
              ),
            )
          : Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: palette.muted,
            ),
      onTap: _busy
          ? null
          : () {
              AppHaptics.selection();
              checkAndShowUpdate(context, onBusy: _setBusy);
            },
    );
  }
}

class _FeatureCard extends StatelessWidget {
  const _FeatureCard({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return InstrumentCard(
      borderRadius: 22,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: TextStyle(
              color: palette.ink,
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: TextStyle(
              color: palette.muted,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.title,
    required this.trailing,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final Widget trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    final content = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 52),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Icon(icon, color: palette.accentStrong, size: 20),
            const SizedBox(width: 14),
            Text(
              title,
              style: TextStyle(
                color: palette.ink,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Align(
                alignment: Alignment.centerRight,
                child: trailing,
              ),
            ),
          ],
        ),
      ),
    );

    if (onTap == null) {
      return content;
    }

    return InkWell(
      onTap: onTap,
      child: content,
    );
  }
}
