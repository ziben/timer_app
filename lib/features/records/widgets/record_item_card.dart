import 'package:flutter/material.dart';

import '../../../core/design_system/app_surfaces.dart';
import '../../../core/design_system/app_tokens.dart';
import '../../../models/timer_record.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/time_formatter.dart';

/// 记录项卡片：点击可编辑标签，左滑可快捷删除并支持撤销。
class RecordItemCard extends StatelessWidget {
  const RecordItemCard({
    super.key,
    required this.record,
    required this.onEditTags,
    required this.onDeleteConfirmedDialog,
    required this.onSwipeDelete,
  });

  final TimerRecord record;
  final VoidCallback onEditTags;
  final VoidCallback onDeleteConfirmedDialog;
  final VoidCallback onSwipeDelete;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final brightness = Theme.of(context).brightness;
    final isEffective = record.duration >= 15;
    final durationColor = isEffective ? palette.success : palette.warm;
    final durationBg = isEffective ? palette.successSoft : palette.warmSoft;

    final card = InstrumentCard(
      margin: const EdgeInsets.only(bottom: 10),
      borderRadius: 20,
      padding: const EdgeInsets.all(16),
      onTap: record.id == null ? null : onEditTags,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.play_arrow_rounded,
                          color: palette.success,
                          size: 18,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          TimeFormatter.formatDateTime(record.startTime),
                          style: TextStyle(
                            color: palette.ink,
                            fontWeight: FontWeight.w700,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                    if (record.endTime != null)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.stop_rounded,
                            color: palette.danger,
                            size: 18,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            TimeFormatter.formatDateTime(record.endTime!),
                            style: TextStyle(
                              color: palette.muted,
                              fontWeight: FontWeight.w600,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                icon: Icon(
                  Icons.more_horiz_rounded,
                  color: palette.muted,
                ),
                onSelected: (value) {
                  if (value == 'edit_tags') {
                    onEditTags();
                  } else if (value == 'delete') {
                    onDeleteConfirmedDialog();
                  }
                },
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: 'edit_tags',
                    child: Row(
                      children: [
                        Icon(Icons.label_outline_rounded, color: palette.ink),
                        const SizedBox(width: 8),
                        const Text('编辑标签'),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: Row(
                      children: [
                        Icon(
                          Icons.delete_outline_rounded,
                          color: palette.danger,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '删除',
                          style: TextStyle(color: palette.danger),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: durationBg,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.timer_outlined,
                      color: durationColor,
                      size: 15,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      record.formattedDuration,
                      style: TextStyle(
                        color: durationColor,
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              if (record.tags != null && record.tags!.isNotEmpty) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: record.tags!.map((tag) {
                      final tagColor = AppTagColors.resolve(tag, brightness);
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: tagColor.bg,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          tag,
                          style: TextStyle(
                            color: tagColor.fg,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );

    if (record.id == null) return card;

    return Dismissible(
      key: ValueKey('record_${record.id}'),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => onSwipeDelete(),
      background: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        alignment: Alignment.centerRight,
        decoration: BoxDecoration(
          color: palette.dangerSoft,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.delete_outline_rounded, color: palette.danger),
            const SizedBox(width: 6),
            Text(
              '删除',
              style: TextStyle(
                color: palette.danger,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
      child: card,
    );
  }
}
