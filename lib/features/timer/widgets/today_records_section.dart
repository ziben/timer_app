import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/design_system/app_surfaces.dart';
import '../../../core/design_system/app_tokens.dart';
import '../../../models/timer_record.dart';
import '../../../providers/records_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/time_formatter.dart';

class TodayRecordsHeader extends StatelessWidget {
  const TodayRecordsHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Selector<
        RecordsProvider,
        ({
          int count,
          int totalSeconds,
          bool isLoading,
        })>(
      selector: (_, p) => (
        count: p.todayRecords.length,
        totalSeconds: p.todayTotalDuration,
        isLoading: p.isLoadingToday,
      ),
      builder: (context, data, _) {
        final summary = data.totalSeconds > 0
            ? '${data.count} 次 · ${TimeFormatter.formatDurationCompactChinese(data.totalSeconds)}'
            : '${data.count} 次';

        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '今天的记录',
                  style: TextStyle(
                    color: palette.ink,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              if (!data.isLoading)
                Text(
                  summary,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class TodayRecordsSliverList extends StatelessWidget {
  const TodayRecordsSliverList({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Selector<
        RecordsProvider,
        ({
          bool isLoading,
          List<TimerRecord> records,
        })>(
      selector: (_, p) => (
        isLoading: p.isLoadingToday,
        records: p.todayRecords,
      ),
      builder: (context, data, _) {
        if (data.isLoading) {
          return const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(28),
              child: Center(child: CircularProgressIndicator()),
            ),
          );
        }

        if (data.records.isEmpty) {
          return SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Text(
                '完成第一次计时后，记录会显示在这里。',
                style: TextStyle(
                  color: palette.muted,
                  fontSize: 15,
                ),
              ),
            ),
          );
        }

        return SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverList.builder(
            itemCount: data.records.length,
            itemBuilder: (context, index) {
              return _TodayRecordCard(record: data.records[index]);
            },
          ),
        );
      },
    );
  }
}

class _TodayRecordCard extends StatelessWidget {
  const _TodayRecordCard({required this.record});

  final TimerRecord record;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final brightness = Theme.of(context).brightness;
    final durationColor =
        record.duration >= 15 ? palette.success : palette.warm;
    final durationBackground =
        record.duration >= 15 ? palette.successSoft : palette.warmSoft;
    final endTime = record.endTime == null
        ? '进行中'
        : TimeFormatter.formatTime(record.endTime!);
    final firstTag =
        (record.tags != null && record.tags!.isNotEmpty) ? record.tags!.first : null;
    final tagColor =
        firstTag != null ? AppTagColors.resolve(firstTag, brightness) : null;

    return InstrumentCard(
      margin: const EdgeInsets.only(bottom: 10),
      borderRadius: 20,
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: tagColor?.bg ?? palette.accentSoft,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              Icons.timelapse_rounded,
              color: tagColor?.fg ?? palette.accentStrong,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${TimeFormatter.formatTime(record.startTime)} — $endTime',
                  style: TextStyle(
                    color: palette.ink,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (record.tags != null && record.tags!.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Text(
                    record.tags!.join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: durationBackground,
              borderRadius: BorderRadius.circular(99),
            ),
            child: Text(
              record.formattedDuration,
              style: TextStyle(
                color: durationColor,
                fontWeight: FontWeight.w800,
                fontSize: 12,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
