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
        text: '${AppConstants.appName} ${AppConstants.fullVersion}',
      ),
    );
    if (!context.mounted) return;
    AppFeedback.showToast(context, '已复制版本信息');
  }

  void _openLicensePage(BuildContext context) {
    AppHaptics.selection();
    showLicensePage(
      context: context,
      applicationName: AppConstants.appName,
      applicationVersion: AppConstants.fullVersion,
      applicationIcon: const Padding(
        padding: EdgeInsets.only(bottom: 8),
        child: _AppMark(size: 60),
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
          if (themeProvider != null) ...[
            const SliverToBoxAdapter(child: _SectionLabel('外观')),
            SliverToBoxAdapter(child: _buildAppearanceCard(themeProvider)),
          ],
          const SliverToBoxAdapter(child: _SectionLabel('应用')),
          SliverToBoxAdapter(child: _buildAppGroup(context)),
          const SliverToBoxAdapter(child: _SectionLabel('数据与隐私')),
          SliverToBoxAdapter(child: _buildDataGroup(context)),
          SliverPadding(
            padding: EdgeInsets.only(
              bottom: 24 + MediaQuery.paddingOf(context).bottom,
            ),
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
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(16, 26, 16, 16),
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
          children: [
            const ExcludeSemantics(child: _AppMark()),
            const SizedBox(height: 14),
            Text(
              AppConstants.appName,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: palette.overviewFg,
                fontSize: 24,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              AppConstants.appTagline,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: palette.overviewMuted,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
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
            const SizedBox(height: 22),
            _buildFeatureGrid(context),
          ],
        ),
      ),
    );
  }

  Widget _buildFeatureGrid(BuildContext context) {
    final palette = context.palette;

    Widget pair(Widget a, Widget b) => IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: a),
          const SizedBox(width: 10),
          Expanded(child: b),
        ],
      ),
    );

    return Column(
      children: [
        pair(
          _FeatureTile(
            icon: Icons.timer_outlined,
            color: palette.accent,
            title: '双模式计时',
            subtitle: '正倒计时与番茄循环',
          ),
          _FeatureTile(
            icon: Icons.insights_rounded,
            color: palette.success,
            title: '专注洞察',
            subtitle: '目标、趋势与标签分布',
          ),
        ),
        const SizedBox(height: 10),
        pair(
          _FeatureTile(
            icon: Icons.storage_rounded,
            color: palette.warm,
            title: '本地优先',
            subtitle: 'SQLite 离线持久保存',
          ),
          _FeatureTile(
            icon: Icons.sync_alt_rounded,
            color: palette.overviewFg,
            title: '数据可控',
            subtitle: '支持 JSON 备份与导入',
          ),
        ),
      ],
    );
  }

  Widget _buildAppearanceCard(ThemeProvider themeProvider) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: InstrumentCard(
        borderRadius: 24,
        padding: const EdgeInsets.all(10),
        child: SizedBox(
          width: double.infinity,
          child: SegmentedButton<ThemeMode>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: ThemeMode.system, label: Text('跟随系统')),
              ButtonSegment(value: ThemeMode.light, label: Text('浅色')),
              ButtonSegment(value: ThemeMode.dark, label: Text('深色')),
            ],
            selected: {themeProvider.themeMode},
            onSelectionChanged: (selection) {
              AppHaptics.selection();
              themeProvider.setThemeMode(selection.first);
            },
            style: const ButtonStyle(
              padding: WidgetStatePropertyAll(
                EdgeInsets.symmetric(horizontal: 4),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAppGroup(BuildContext context) {
    final palette = context.palette;

    return _GroupCard(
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
                  style: _trailingStyle(palette, tabular: true),
                ),
              ),
              const SizedBox(width: 6),
              Icon(Icons.copy_rounded, size: 16, color: palette.muted),
            ],
          ),
          onTap: () => _copyVersion(context),
        ),
        const _UpdateRow(),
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
    );
  }

  Widget _buildDataGroup(BuildContext context) {
    final palette = context.palette;

    return _GroupCard(
      children: [
        _InfoRow(
          icon: Icons.folder_outlined,
          title: '本地数据',
          trailing: Selector<RecordsProvider, ({int totalCount, int dayCount})>(
            selector: (_, p) => (
              totalCount: p.totalRecordsCount,
              dayCount: p.dailyStats.length,
            ),
            builder: (_, data, _) {
              final label = data.totalCount == 0
                  ? '暂无记录'
                  : '${data.totalCount} 条 · ${data.dayCount} 天';
              return Text(label, style: _trailingStyle(palette, tabular: true));
            },
          ),
        ),
        _InfoRow(
          icon: Icons.shield_outlined,
          title: '数据存储',
          trailing: Text('仅保存在本机', style: _trailingStyle(palette)),
        ),
      ],
    );
  }
}

TextStyle _trailingStyle(AppPalette palette, {bool tabular = false}) {
  return TextStyle(
    color: palette.muted,
    fontSize: 13,
    fontWeight: FontWeight.w700,
    fontFeatures: tabular ? const [FontFeature.tabularFigures()] : null,
  );
}

class _AppMark extends StatelessWidget {
  const _AppMark({this.size = 72});

  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [palette.accent, palette.accentStrong],
        ),
        borderRadius: BorderRadius.circular(size * 0.3),
        boxShadow: [
          BoxShadow(
            color: palette.accent.withValues(alpha: 0.35),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Icon(Icons.timer_rounded, color: Colors.white, size: size * 0.52),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: TextStyle(
            color: context.palette.muted,
            fontSize: 13,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.2,
          ),
        ),
      ),
    );
  }
}

class _GroupCard extends StatelessWidget {
  const _GroupCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: InstrumentCard(
        borderRadius: 24,
        padding: EdgeInsets.zero,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(23),
          child: Material(
            type: MaterialType.transparency,
            child: Column(
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0)
                    Divider(height: 1, indent: 64, color: palette.line),
                  children[i],
                ],
              ],
            ),
          ),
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
          : Icon(Icons.chevron_right_rounded, size: 20, color: palette.muted),
      onTap: _busy
          ? null
          : () {
              AppHaptics.selection();
              checkAndShowUpdate(context, onBusy: _setBusy);
            },
    );
  }
}

class _FeatureTile extends StatelessWidget {
  const _FeatureTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.overviewFg.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.overviewFg.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 10),
          Text(
            title,
            style: TextStyle(
              color: palette.overviewFg,
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: palette.overviewMuted,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              height: 1.3,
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
      constraints: const BoxConstraints(minHeight: 56),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: palette.accentSoft,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, color: palette.accentStrong, size: 18),
            ),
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
              child: Align(alignment: Alignment.centerRight, child: trailing),
            ),
          ],
        ),
      ),
    );

    if (onTap == null) {
      return content;
    }

    return InkWell(onTap: onTap, child: content);
  }
}
