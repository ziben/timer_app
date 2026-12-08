import 'package:flutter/material.dart';

import '../../../core/design_system/app_feedback.dart';
import '../../../core/design_system/app_surfaces.dart';
import '../../../core/design_system/app_tokens.dart';
import '../../../providers/records_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/time_formatter.dart';

/// 标签分布卡片：采用语义色板区分各标签，支持点击任意标签跳转至记录页自动筛选。
class TagDistributionCard extends StatelessWidget {
  const TagDistributionCard({
    super.key,
    required this.tagStats,
    this.onTapTag,
  });

  final List<TagStatItem> tagStats;
  final void Function(String tag)? onTapTag;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final brightness = Theme.of(context).brightness;
    final topTags = tagStats.take(6).toList();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
      child: InstrumentCard(
        borderRadius: 24,
        padding: const EdgeInsets.all(18),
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
              final colors = AppTagColors.resolve(item.tag, brightness);
              final barColor =
                  item.tag == '未分类' ? palette.muted : colors.fg;
              final clickable = onTapTag != null && item.tag != '未分类';

              final row = Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: barColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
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
                        valueColor: AlwaysStoppedAnimation<Color>(barColor),
                      ),
                    ),
                  ],
                ),
              );

              if (!clickable) return row;
              return InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () {
                  AppHaptics.selection();
                  onTapTag!(item.tag);
                },
                child: row,
              );
            }),
          ],
        ),
      ),
    );
  }
}
