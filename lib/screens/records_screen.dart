import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/timer_record.dart';
import '../providers/records_provider.dart';
import '../theme/app_theme.dart';
import '../utils/time_formatter.dart';
import '../widgets/liquid_glass.dart';

class RecordsScreen extends StatefulWidget {
  const RecordsScreen({super.key});

  @override
  State<RecordsScreen> createState() => _RecordsScreenState();
}

class _RecordsScreenState extends State<RecordsScreen> {
  final Map<String, bool> _expandedDates = {};

  bool _isDateExpanded(String date) {
    if (_expandedDates.containsKey(date)) {
      return _expandedDates[date]!;
    }
    final now = DateTime.now();
    final today = DateFormat('yyyy-MM-dd').format(now);
    final yesterday = DateFormat('yyyy-MM-dd')
        .format(now.subtract(const Duration(days: 1)));
    return date == today || date == yesterday;
  }

  Future<void> _selectDate(RecordsProvider recordsProvider) async {
    final now = DateTime.now();
    final parsed = recordsProvider.selectedDate != null
        ? DateTime.tryParse(recordsProvider.selectedDate!)
        : null;
    final initialDate = (parsed != null &&
            !parsed.isBefore(DateTime(2020)) &&
            !parsed.isAfter(now))
        ? parsed
        : now;

    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(2020),
      lastDate: now,
    );

    if (picked != null && mounted) {
      await recordsProvider.setSelectedDate(
        DateFormat('yyyy-MM-dd').format(picked),
      );
    }
  }

  Future<void> _deleteRecord(
    RecordsProvider recordsProvider,
    TimerRecord record,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认删除'),
        content: const Text('确定要删除这条计时记录吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text(
              '删除',
              style: TextStyle(color: AppColors.danger),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true && record.id != null) {
      final deleted = await recordsProvider.deleteRecord(record.id!);
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              behavior: SnackBarBehavior.floating,
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 104),
              content: Text(deleted ? '记录已删除' : '删除记录失败'),
              backgroundColor: deleted ? AppColors.ink : AppColors.danger,
            ),
          );
      }
    }
  }

  int _getTotalDurationForDate(List<TimerRecord> records) {
    return records.fold(0, (sum, record) => sum + record.duration);
  }

  Widget _buildGroupedRecordList(Map<String, List<TimerRecord>> grouped) {
    final sortedDates = grouped.keys.toList()
      ..sort((a, b) => b.compareTo(a));

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
      itemCount: sortedDates.length,
      itemBuilder: (context, index) {
        final date = sortedDates[index];
        final records = grouped[date]!;
        final totalDuration = _getTotalDurationForDate(records);
        final isExpanded = _isDateExpanded(date);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: () {
                setState(() {
                  _expandedDates[date] = !isExpanded;
                });
              },
              borderRadius: BorderRadius.circular(18),
              child: Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.line),
                ),
                child: Row(
                  children: [
                    Icon(
                      isExpanded
                          ? Icons.expand_less_rounded
                          : Icons.expand_more_rounded,
                      color: AppColors.accentStrong,
                      size: 22,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        TimeFormatter.formatDisplayDate(date),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.accentSoft,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        '${records.length}条 · ${TimeFormatter.formatDurationChinese(totalDuration)}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.accentStrong,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (isExpanded) ...records.map(_buildRecordCard),
            const SizedBox(height: 8),
          ],
        );
      },
    );
  }

  Widget _buildRecordList(List<TimerRecord> records) {
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
      itemCount: records.length,
      itemBuilder: (context, index) => _buildRecordCard(records[index]),
    );
  }

  Widget _buildRecordCard(TimerRecord record) {
    final recordsProvider = context.read<RecordsProvider>();
    final isEffective = record.duration >= 15;
    final durationColor = isEffective ? AppColors.success : AppColors.warm;
    final durationBg =
        isEffective ? AppColors.successSoft : AppColors.warmSoft;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.line),
      ),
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
                        const Icon(
                          Icons.play_arrow_rounded,
                          color: AppColors.success,
                          size: 18,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          TimeFormatter.formatDateTime(record.startTime),
                          style: const TextStyle(
                            color: AppColors.ink,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    if (record.endTime != null)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.stop_rounded,
                            color: AppColors.danger,
                            size: 18,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            TimeFormatter.formatDateTime(record.endTime!),
                            style: const TextStyle(
                              color: AppColors.muted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                icon: const Icon(
                  Icons.more_horiz_rounded,
                  color: AppColors.muted,
                ),
                onSelected: (value) {
                  if (value == 'delete') {
                    _deleteRecord(recordsProvider, record);
                  }
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(
                    value: 'delete',
                    child: Row(
                      children: [
                        Icon(Icons.delete_outline_rounded, color: AppColors.danger),
                        SizedBox(width: 8),
                        Text(
                          '删除',
                          style: TextStyle(color: AppColors.danger),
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
                    children: record.tags!
                        .map(
                          (tag) => Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.accentSoft,
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text(
                              tag,
                              style: const TextStyle(
                                color: AppColors.accentStrong,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<RecordsProvider>(
      builder: (context, recordsProvider, _) {
        final selectedDate = recordsProvider.selectedDate;
        final records = recordsProvider.records;

        return Scaffold(
          backgroundColor: AppColors.canvas,
          body: Column(
            children: [
              SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                  child: LiquidGlassSurface(
                    borderRadius: BorderRadius.circular(26),
                    padding: const EdgeInsets.fromLTRB(18, 9, 8, 9),
                    semanticLabel: '记录工具栏',
                    child: Row(
                      children: [
                        const Expanded(
                          child: Text(
                            '记录',
                            style: TextStyle(
                              color: AppColors.ink,
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (selectedDate != null)
                          GlassIconButton(
                            icon: Icons.filter_alt_off_rounded,
                            tooltip: '清除日期筛选',
                            onPressed: () =>
                                recordsProvider.setSelectedDate(null),
                            tint: AppColors.warmSoft,
                            foregroundColor: AppColors.ink,
                          ),
                        GlassIconButton(
                          icon: Icons.calendar_month_rounded,
                          tooltip: '选择日期',
                          onPressed: () => _selectDate(recordsProvider),
                        ),
                        GlassIconButton(
                          icon: Icons.refresh_rounded,
                          tooltip: '刷新记录',
                          onPressed: recordsProvider.loadRecords,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (selectedDate != null)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: AppColors.accentSoft,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.filter_list_rounded,
                        color: AppColors.accentStrong,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '筛选日期: $selectedDate',
                          style: const TextStyle(
                            color: AppColors.accentStrong,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: recordsProvider.isLoadingRecords
                    ? const Center(child: CircularProgressIndicator())
                    : recordsProvider.recordsError != null
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Text(
                                recordsProvider.recordsError!,
                                style: const TextStyle(
                                  color: AppColors.danger,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          )
                        : records.isEmpty
                            ? Center(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(
                                      Icons.receipt_long_rounded,
                                      size: 56,
                                      color: AppColors.muted,
                                    ),
                                    const SizedBox(height: 14),
                                    Text(
                                      selectedDate != null
                                          ? '该日期无计时记录'
                                          : '暂无计时记录',
                                      style: const TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.ink,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    const Text(
                                      '完成第一次计时后，记录会显示在这里。',
                                      style: TextStyle(color: AppColors.muted),
                                    ),
                                  ],
                                ),
                              )
                            : RefreshIndicator(
                                onRefresh: recordsProvider.loadRecords,
                                child: selectedDate != null
                                    ? _buildRecordList(records)
                                    : _buildGroupedRecordList(
                                        recordsProvider.groupedRecords,
                                      ),
                              ),
              ),
            ],
          ),
        );
      },
    );
  }
}
