import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../constants/app_constants.dart';
import '../core/design_system/app_feedback.dart';
import '../core/design_system/app_surfaces.dart';
import '../core/navigation/app_tab_controller.dart';
import '../domain/services/records_aggregator.dart';
import '../features/records/widgets/edit_tags_sheet.dart';
import '../features/records/widgets/manual_record_sheet.dart';
import '../features/records/widgets/record_item_card.dart';
import '../features/records/widgets/records_filter_bar.dart';
import '../models/timer_record.dart';
import '../providers/records_provider.dart';
import '../providers/timer_provider.dart';
import '../theme/app_theme.dart';
import '../utils/time_formatter.dart';

class RecordsScreen extends StatefulWidget {
  const RecordsScreen({super.key});

  @override
  State<RecordsScreen> createState() => _RecordsScreenState();
}

class _RecordsScreenState extends State<RecordsScreen> {
  final Map<String, bool> _expandedDates = {};
  final TextEditingController _searchController = TextEditingController();
  bool _showSearchField = false;
  AppTabController? _tabController;
  int _lastHandledFilterEpoch = -1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    try {
      final controller = context.read<AppTabController>();
      if (_tabController != controller) {
        _tabController?.removeListener(_onTabControllerChanged);
        _tabController = controller;
        _tabController!.addListener(_onTabControllerChanged);
      }
      _consumeCrossTabFilterIfNeeded();
    } catch (_) {
      // 独立测试上下文可能不注入 AppTabController
    }
  }

  @override
  void dispose() {
    _tabController?.removeListener(_onTabControllerChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _onTabControllerChanged() {
    _consumeCrossTabFilterIfNeeded();
  }

  void _consumeCrossTabFilterIfNeeded() {
    final controller = _tabController;
    if (controller == null || !mounted) return;
    if (controller.filterEpoch == _lastHandledFilterEpoch) return;
    final pending = controller.consumePendingFilter();
    if (pending == null) return;
    _lastHandledFilterEpoch = controller.filterEpoch;
    final recordsProvider = context.read<RecordsProvider>();
    if (pending.date != null) {
      _expandedDates[pending.date!] = true;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      recordsProvider.applyFilters(
        date: pending.date,
        tag: pending.tag,
      );
    });
  }

  bool _isDateExpanded(String date, String today, String yesterday) {
    if (_expandedDates.containsKey(date)) {
      return _expandedDates[date]!;
    }
    return date == today || date == yesterday;
  }

  Future<void> _selectDate(RecordsProvider recordsProvider) async {
    AppHaptics.selection();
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
        TimeFormatter.formatDate(picked),
      );
    }
  }

  List<String> _resolveAvailableTags(BuildContext context) {
    try {
      return context.read<TimerProvider>().allAvailableTags;
    } catch (_) {
      return AppConstants.presetTags;
    }
  }

  Future<void> _showManualRecordSheet(RecordsProvider recordsProvider) async {
    AppHaptics.selection();
    final availableTags = List<String>.from(_resolveAvailableTags(context));

    final added = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ManualRecordSheet(
        recordsProvider: recordsProvider,
        availableTags: availableTags,
      ),
    );

    if (added == true && mounted) {
      AppFeedback.showToast(context, '已补录一条记录');
    }
  }

  Future<void> _showEditTagsSheet(
    RecordsProvider recordsProvider,
    TimerRecord record,
  ) async {
    if (record.id == null) return;
    AppHaptics.selection();
    final availableTags = List<String>.from(_resolveAvailableTags(context));

    final savedTags = await showModalBottomSheet<List<String>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => EditTagsSheet(
        initialTags: record.tags ?? const <String>[],
        availableTags: availableTags,
      ),
    );

    if (savedTags == null || !mounted) return;
    final ok = await recordsProvider.updateRecordTags(record.id!, savedTags);
    if (!mounted) return;
    AppFeedback.showToast(
      context,
      ok ? '标签已更新' : '更新标签失败',
      isError: !ok,
    );
  }

  Future<void> _performDeleteWithUndo(
    RecordsProvider recordsProvider,
    TimerRecord record,
  ) async {
    if (record.id == null) return;
    AppHaptics.light();
    final deleted = await recordsProvider.deleteRecord(record.id!);
    if (!mounted) return;
    AppFeedback.showToast(
      context,
      deleted ? '记录已删除' : '删除记录失败',
      isError: !deleted,
      duration: const Duration(seconds: 4),
      actionLabel: deleted ? '撤销' : null,
      onAction: deleted
          ? () {
              AppHaptics.selection();
              recordsProvider.restoreRecord(record);
            }
          : null,
    );
  }

  Future<void> _deleteRecordWithDialog(
    RecordsProvider recordsProvider,
    TimerRecord record,
  ) async {
    final palette = context.palette;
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
            child: Text(
              '删除',
              style: TextStyle(color: palette.danger),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _performDeleteWithUndo(recordsProvider, record);
    }
  }

  Widget _buildVirtualizedGroupedList(
    RecordsProvider recordsProvider,
    Map<String, List<TimerRecord>> grouped,
    List<String> sortedDates,
  ) {
    final palette = context.palette;
    final now = DateTime.now();
    final today = TimeFormatter.formatDate(now);
    final yesterday = TimeFormatter.formatDate(
      now.subtract(const Duration(days: 1)),
    );

    final items = RecordsAggregator.flattenGrouped(
      grouped,
      sortedDates,
      _expandedDates,
      today,
      yesterday,
    );

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        switch (item) {
          case RecordsDateHeaderItem():
            final isExpanded = _isDateExpanded(item.date, today, yesterday);
            return Padding(
              padding: EdgeInsets.only(top: index == 0 ? 0 : 8),
              child: InkWell(
                onTap: () {
                  AppHaptics.selection();
                  setState(() {
                    _expandedDates[item.date] = !isExpanded;
                  });
                },
                borderRadius: BorderRadius.circular(18),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    vertical: 12,
                    horizontal: 16,
                  ),
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: palette.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: palette.line),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isExpanded
                            ? Icons.expand_less_rounded
                            : Icons.expand_more_rounded,
                        color: palette.accentStrong,
                        size: 22,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          TimeFormatter.formatDisplayDate(item.date),
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: palette.ink,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: palette.accentSoft,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          '${item.count}条 · ${TimeFormatter.formatDurationChinese(item.totalSeconds)}',
                          style: TextStyle(
                            fontSize: 12,
                            color: palette.accentStrong,
                            fontWeight: FontWeight.w700,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          case RecordsEntryItem():
            return RecordItemCard(
              record: item.record,
              onEditTags: () =>
                  _showEditTagsSheet(recordsProvider, item.record),
              onDeleteConfirmedDialog: () =>
                  _deleteRecordWithDialog(recordsProvider, item.record),
              onSwipeDelete: () =>
                  _performDeleteWithUndo(recordsProvider, item.record),
            );
        }
      },
    );
  }

  Widget _buildRecordList(
    RecordsProvider recordsProvider,
    List<TimerRecord> records,
  ) {
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
      itemCount: records.length,
      itemBuilder: (context, index) {
        final record = records[index];
        return RecordItemCard(
          record: record,
          onEditTags: () => _showEditTagsSheet(recordsProvider, record),
          onDeleteConfirmedDialog: () =>
              _deleteRecordWithDialog(recordsProvider, record),
          onSwipeDelete: () =>
              _performDeleteWithUndo(recordsProvider, record),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Consumer<RecordsProvider>(
      builder: (context, recordsProvider, _) {
        final selectedDate = recordsProvider.selectedDate;
        final selectedTag = recordsProvider.selectedTag;
        final searchQuery = recordsProvider.searchQuery;
        final records = recordsProvider.records;
        final hasActiveFilter = selectedDate != null ||
            selectedTag != null ||
            searchQuery.trim().isNotEmpty;

        return Scaffold(
          backgroundColor: Colors.transparent,
          body: Column(
            children: [
              SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                  child: InstrumentCard(
                    borderRadius: 24,
                    padding: const EdgeInsets.fromLTRB(18, 10, 10, 10),
                    semanticLabel: '记录工具栏',
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '记录',
                            style: TextStyle(
                              color: palette.ink,
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (selectedDate != null) ...[
                          TactileIconButton(
                            icon: Icons.filter_alt_off_rounded,
                            tooltip: '清除日期筛选',
                            onPressed: () {
                              AppHaptics.selection();
                              recordsProvider.setSelectedDate(null);
                            },
                            backgroundColor: palette.warmSoft,
                            foregroundColor: palette.ink,
                          ),
                          const SizedBox(width: 6),
                        ],
                        TactileIconButton(
                          icon: _showSearchField
                              ? Icons.search_off_rounded
                              : Icons.search_rounded,
                          tooltip: _showSearchField ? '收起搜索' : '搜索记录',
                          backgroundColor:
                              _showSearchField ? palette.accentSoft : null,
                          foregroundColor:
                              _showSearchField ? palette.accentStrong : null,
                          onPressed: () {
                            AppHaptics.selection();
                            setState(() {
                              if (_showSearchField) {
                                _searchController.clear();
                                recordsProvider.setSearchQuery('');
                              }
                              _showSearchField = !_showSearchField;
                            });
                          },
                        ),
                        const SizedBox(width: 6),
                        TactileIconButton(
                          icon: Icons.add_rounded,
                          tooltip: '手动补录记录',
                          onPressed: () =>
                              _showManualRecordSheet(recordsProvider),
                        ),
                        const SizedBox(width: 6),
                        TactileIconButton(
                          icon: Icons.calendar_month_rounded,
                          tooltip: '选择日期',
                          onPressed: () => _selectDate(recordsProvider),
                        ),
                        const SizedBox(width: 6),
                        TactileIconButton(
                          icon: Icons.refresh_rounded,
                          tooltip: '刷新记录',
                          onPressed: () {
                            AppHaptics.selection();
                            recordsProvider.loadRecords();
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              RecordsFilterBar(
                recordsProvider: recordsProvider,
                showSearchField: _showSearchField,
                searchController: _searchController,
                onCloseSearch: () => setState(() => _showSearchField = false),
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
                                style: TextStyle(
                                  color: palette.danger,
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
                                    Icon(
                                      Icons.receipt_long_rounded,
                                      size: 56,
                                      color: palette.muted,
                                    ),
                                    const SizedBox(height: 14),
                                    Text(
                                      hasActiveFilter
                                          ? '当前筛选条件下无计时记录'
                                          : '暂无计时记录',
                                      style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w800,
                                        color: palette.ink,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      '完成第一次计时后，记录会显示在这里。',
                                      style: TextStyle(color: palette.muted),
                                    ),
                                    const SizedBox(height: 16),
                                    if (hasActiveFilter)
                                      OutlinedButton.icon(
                                        onPressed: () {
                                          AppHaptics.selection();
                                          _searchController.clear();
                                          recordsProvider.applyFilters(
                                            date: null,
                                            tag: null,
                                            query: '',
                                          );
                                        },
                                        icon: const Icon(
                                          Icons.filter_alt_off_rounded,
                                          size: 18,
                                        ),
                                        label: const Text('清除全部筛选'),
                                        style: OutlinedButton.styleFrom(
                                          shape: const StadiumBorder(),
                                        ),
                                      )
                                    else
                                      OutlinedButton.icon(
                                        onPressed: () => _showManualRecordSheet(
                                          recordsProvider,
                                        ),
                                        icon: const Icon(
                                          Icons.add_rounded,
                                          size: 18,
                                        ),
                                        label: const Text('手动补录'),
                                        style: OutlinedButton.styleFrom(
                                          shape: const StadiumBorder(),
                                        ),
                                      ),
                                  ],
                                ),
                              )
                            : RefreshIndicator(
                                onRefresh: recordsProvider.loadRecords,
                                child: selectedDate != null
                                    ? _buildRecordList(recordsProvider, records)
                                    : _buildVirtualizedGroupedList(
                                        recordsProvider,
                                        recordsProvider.groupedRecords,
                                        recordsProvider.sortedGroupDates,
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
