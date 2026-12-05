import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../constants/app_constants.dart';
import '../models/timer_record.dart';
import '../providers/records_provider.dart';
import '../providers/timer_provider.dart';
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

  bool _isDateExpanded(String date, String today, String yesterday) {
    if (_expandedDates.containsKey(date)) {
      return _expandedDates[date]!;
    }
    return date == today || date == yesterday;
  }

  Future<void> _selectDate(RecordsProvider recordsProvider) async {
    HapticFeedback.selectionClick();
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
    HapticFeedback.selectionClick();
    final availableTags = List<String>.from(_resolveAvailableTags(context));

    final added = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ManualRecordSheet(
        recordsProvider: recordsProvider,
        availableTags: availableTags,
      ),
    );

    if (added == true && mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            behavior: SnackBarBehavior.floating,
            margin: EdgeInsets.fromLTRB(16, 0, 16, 104),
            content: Text('已补录一条记录'),
          ),
        );
    }
  }

  Future<void> _showEditTagsSheet(
    RecordsProvider recordsProvider,
    TimerRecord record,
  ) async {
    if (record.id == null) return;
    HapticFeedback.selectionClick();
    final availableTags = List<String>.from(_resolveAvailableTags(context));

    final savedTags = await showModalBottomSheet<List<String>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _EditTagsSheet(
        initialTags: record.tags ?? const <String>[],
        availableTags: availableTags,
      ),
    );

    if (savedTags == null || !mounted) return;
    final ok = await recordsProvider.updateRecordTags(record.id!, savedTags);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 104),
          content: Text(ok ? '标签已更新' : '更新标签失败'),
        ),
      );
  }

  Future<void> _deleteRecord(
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

    if (confirmed == true && record.id != null) {
      HapticFeedback.lightImpact();
      final deleted = await recordsProvider.deleteRecord(record.id!);
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              behavior: SnackBarBehavior.floating,
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 104),
              duration: const Duration(seconds: 4),
              content: Text(deleted ? '记录已删除' : '删除记录失败'),
              backgroundColor: deleted ? palette.overviewBg : palette.danger,
              action: deleted
                  ? SnackBarAction(
                      label: '撤销',
                      textColor: palette.accentStrong,
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        recordsProvider.restoreRecord(record);
                      },
                    )
                  : null,
            ),
          );
      }
    }
  }

  int _getTotalDurationForDate(List<TimerRecord> records) {
    return records.fold(0, (sum, record) => sum + record.duration);
  }

  Widget _buildGroupedRecordList(
    Map<String, List<TimerRecord>> grouped,
    List<String> sortedDates,
  ) {
    final palette = context.palette;
    final now = DateTime.now();
    final today = TimeFormatter.formatDate(now);
    final yesterday = TimeFormatter.formatDate(
      now.subtract(const Duration(days: 1)),
    );

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
      itemCount: sortedDates.length,
      itemBuilder: (context, index) {
        final date = sortedDates[index];
        final records = grouped[date]!;
        final totalDuration = _getTotalDurationForDate(records);
        final isExpanded = _isDateExpanded(date, today, yesterday);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: () {
                HapticFeedback.selectionClick();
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
                        TimeFormatter.formatDisplayDate(date),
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
                        '${records.length}条 · ${TimeFormatter.formatDurationChinese(totalDuration)}',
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
    final palette = context.palette;
    final recordsProvider = context.read<RecordsProvider>();
    final isEffective = record.duration >= 15;
    final durationColor = isEffective ? palette.success : palette.warm;
    final durationBg = isEffective ? palette.successSoft : palette.warmSoft;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.line),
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
                    _showEditTagsSheet(recordsProvider, record);
                  } else if (value == 'delete') {
                    _deleteRecord(recordsProvider, record);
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
                    children: record.tags!
                        .map(
                          (tag) => Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: palette.accentSoft,
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text(
                              tag,
                              style: TextStyle(
                                color: palette.accentStrong,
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

  Widget _buildTagFilterStrip(RecordsProvider recordsProvider) {
    final palette = context.palette;
    final tags = recordsProvider.availableFilterTags;
    if (tags.isEmpty) return const SizedBox.shrink();

    final selectedTag = recordsProvider.selectedTag;

    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: const Text('全部'),
              selected: selectedTag == null,
              selectedColor: palette.accentSoft,
              labelStyle: TextStyle(
                color:
                    selectedTag == null ? palette.accentStrong : palette.muted,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
              onSelected: (_) {
                HapticFeedback.selectionClick();
                recordsProvider.setSelectedTag(null);
              },
            ),
          ),
          ...tags.map((tag) {
            final isSelected = selectedTag == tag;
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(tag),
                selected: isSelected,
                selectedColor: palette.accentSoft,
                labelStyle: TextStyle(
                  color: isSelected ? palette.accentStrong : palette.muted,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
                onSelected: (_) {
                  HapticFeedback.selectionClick();
                  recordsProvider.setSelectedTag(isSelected ? null : tag);
                },
              ),
            );
          }),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Consumer<RecordsProvider>(
      builder: (context, recordsProvider, _) {
        final selectedDate = recordsProvider.selectedDate;
        final selectedTag = recordsProvider.selectedTag;
        final records = recordsProvider.records;

        return Scaffold(
          backgroundColor: Colors.transparent,
          body: Column(
            children: [
              SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                  child: LiquidGlassSurface(
                    borderRadius: BorderRadius.circular(26),
                    padding: const EdgeInsets.fromLTRB(18, 9, 8, 9),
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
                          GlassIconButton(
                            icon: Icons.filter_alt_off_rounded,
                            tooltip: '清除日期筛选',
                            onPressed: () {
                              HapticFeedback.selectionClick();
                              recordsProvider.setSelectedDate(null);
                            },
                            tint: palette.warmSoft,
                            foregroundColor: palette.ink,
                          ),
                          const SizedBox(width: 6),
                        ],
                        GlassIconButton(
                          icon: Icons.add_rounded,
                          tooltip: '手动补录记录',
                          onPressed: () =>
                              _showManualRecordSheet(recordsProvider),
                        ),
                        const SizedBox(width: 6),
                        GlassIconButton(
                          icon: Icons.calendar_month_rounded,
                          tooltip: '选择日期',
                          onPressed: () => _selectDate(recordsProvider),
                        ),
                        const SizedBox(width: 6),
                        GlassIconButton(
                          icon: Icons.refresh_rounded,
                          tooltip: '刷新记录',
                          onPressed: () {
                            HapticFeedback.selectionClick();
                            recordsProvider.loadRecords();
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              _buildTagFilterStrip(recordsProvider),
              if (selectedDate != null)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: palette.accentSoft,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.filter_list_rounded,
                        color: palette.accentStrong,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '筛选日期: $selectedDate',
                          style: TextStyle(
                            color: palette.accentStrong,
                            fontWeight: FontWeight.bold,
                            fontFeatures: const [FontFeature.tabularFigures()],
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
                                      selectedDate != null || selectedTag != null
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
                                  ],
                                ),
                              )
                            : RefreshIndicator(
                                onRefresh: recordsProvider.loadRecords,
                                child: selectedDate != null
                                    ? _buildRecordList(records)
                                    : _buildGroupedRecordList(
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

class _EditTagsSheet extends StatefulWidget {
  const _EditTagsSheet({
    required this.initialTags,
    required this.availableTags,
  });

  final List<String> initialTags;
  final List<String> availableTags;

  @override
  State<_EditTagsSheet> createState() => _EditTagsSheetState();
}

class _EditTagsSheetState extends State<_EditTagsSheet> {
  final TextEditingController _inputController = TextEditingController();
  late final List<String> _selectedTags;
  late final List<String> _availableTags;

  @override
  void initState() {
    super.initState();
    _selectedTags = List<String>.from(widget.initialTags);
    _availableTags = List<String>.from(widget.availableTags);
    for (final tag in _selectedTags) {
      if (!_availableTags.contains(tag)) {
        _availableTags.add(tag);
      }
    }
  }

  @override
  void dispose() {
    _inputController.dispose();
    super.dispose();
  }

  void _addTagFromInput() {
    final raw = _inputController.text.trim();
    if (raw.isEmpty) return;
    setState(() {
      if (!_availableTags.contains(raw)) {
        _availableTags.add(raw);
      }
      if (!_selectedTags.contains(raw)) {
        _selectedTags.add(raw);
      }
      _inputController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: LiquidGlassSurface(
            borderRadius: BorderRadius.circular(30),
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            semanticLabel: '编辑标签',
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        '编辑标签',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: () =>
                            Navigator.of(context).pop(_selectedTags),
                        child: const Text('保存'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _availableTags.map((tag) {
                      final isSelected = _selectedTags.contains(tag);
                      return FilterChip(
                        label: Text(tag),
                        selected: isSelected,
                        selectedColor: palette.accentSoft,
                        checkmarkColor: palette.accentStrong,
                        labelStyle: TextStyle(
                          color: isSelected
                              ? palette.accentStrong
                              : palette.muted,
                          fontWeight: FontWeight.w700,
                        ),
                        onSelected: (checked) {
                          HapticFeedback.selectionClick();
                          setState(() {
                            if (checked) {
                              if (!_selectedTags.contains(tag)) {
                                _selectedTags.add(tag);
                              }
                            } else {
                              _selectedTags.remove(tag);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _inputController,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _addTagFromInput(),
                    decoration: InputDecoration(
                      hintText: '新增标签后回车或点击添加',
                      isDense: true,
                      suffixIcon: IconButton(
                        tooltip: '添加标签',
                        onPressed: _addTagFromInput,
                        icon: const Icon(Icons.add_rounded),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ManualRecordSheet extends StatefulWidget {
  const _ManualRecordSheet({
    required this.recordsProvider,
    required this.availableTags,
  });

  final RecordsProvider recordsProvider;
  final List<String> availableTags;

  @override
  State<_ManualRecordSheet> createState() => _ManualRecordSheetState();
}

class _ManualRecordSheetState extends State<_ManualRecordSheet> {
  final TextEditingController _tagController = TextEditingController();
  late DateTime _selectedDate;
  late TimeOfDay _selectedTime;
  int _durationSeconds = 25 * 60;
  late final List<String> _availableTags;
  final List<String> _selectedTags = [];
  bool _isSaving = false;
  String? _errorText;

  static const _quickMinutes = <int>[15, 25, 45, 60];

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final defaultStart = now.subtract(const Duration(minutes: 25));
    _selectedDate = DateTime(
      defaultStart.year,
      defaultStart.month,
      defaultStart.day,
    );
    _selectedTime = TimeOfDay.fromDateTime(defaultStart);
    _availableTags = List<String>.from(widget.availableTags);
  }

  @override
  void dispose() {
    _tagController.dispose();
    super.dispose();
  }

  DateTime get _combinedStartTime => DateTime(
        _selectedDate.year,
        _selectedDate.month,
        _selectedDate.day,
        _selectedTime.hour,
        _selectedTime.minute,
      );

  Future<void> _pickDate() async {
    HapticFeedback.selectionClick();
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate.isAfter(now) ? now : _selectedDate,
      firstDate: DateTime(2020),
      lastDate: now,
    );
    if (picked != null && mounted) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _pickTime() async {
    HapticFeedback.selectionClick();
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
    );
    if (picked != null && mounted) {
      setState(() => _selectedTime = picked);
    }
  }

  Future<void> _pickCustomDuration() async {
    HapticFeedback.selectionClick();
    var tempDuration = Duration(seconds: _durationSeconds);
    final result = await showModalBottomSheet<Duration>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: LiquidGlassSurface(
            borderRadius: BorderRadius.circular(30),
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 12),
            semanticLabel: '自定义补录时长',
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Text(
                      '自定义时长',
                      style: Theme.of(sheetContext).textTheme.titleLarge,
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: () =>
                          Navigator.of(sheetContext).pop(tempDuration),
                      child: const Text('完成'),
                    ),
                  ],
                ),
                SizedBox(
                  height: 180,
                  child: CupertinoTimerPicker(
                    mode: CupertinoTimerPickerMode.hms,
                    initialTimerDuration: tempDuration,
                    onTimerDurationChanged: (duration) {
                      tempDuration = duration;
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (result != null && mounted) {
      setState(() {
        _durationSeconds = result.inSeconds;
        _errorText = null;
      });
    }
  }

  void _addTagFromInput() {
    final raw = _tagController.text.trim();
    if (raw.isEmpty) return;
    setState(() {
      if (!_availableTags.contains(raw)) {
        _availableTags.add(raw);
      }
      if (!_selectedTags.contains(raw)) {
        _selectedTags.add(raw);
      }
      _tagController.clear();
    });
  }

  Future<void> _submit() async {
    if (_isSaving) return;
    if (_durationSeconds <= 0) {
      setState(() => _errorText = '请选择大于 0 的专注时长');
      return;
    }

    HapticFeedback.selectionClick();
    setState(() {
      _isSaving = true;
      _errorText = null;
    });

    final ok = await widget.recordsProvider.addManualRecord(
      startTime: _combinedStartTime,
      durationSeconds: _durationSeconds,
      tags: _selectedTags,
    );
    if (!mounted) return;

    if (!ok) {
      setState(() {
        _isSaving = false;
        _errorText = '补录保存失败，请重试';
      });
      return;
    }

    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final dateText = TimeFormatter.formatDate(_selectedDate);
    final timeText = TimeFormatter.formatTime(_combinedStartTime);

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: LiquidGlassSurface(
            borderRadius: BorderRadius.circular(30),
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            semanticLabel: '补录记录',
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        '补录记录',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: _isSaving ? null : _submit,
                        child: Text(_isSaving ? '保存中...' : '保存'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _isSaving ? null : _pickDate,
                          icon: const Icon(
                            Icons.calendar_today_rounded,
                            size: 16,
                          ),
                          label: Text(
                            dateText,
                            style: const TextStyle(
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _isSaving ? null : _pickTime,
                          icon: const Icon(Icons.schedule_rounded, size: 16),
                          label: Text(
                            timeText,
                            style: const TextStyle(
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    '专注时长',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final minutes in _quickMinutes)
                        ChoiceChip(
                          label: Text('$minutes 分钟'),
                          selected: _durationSeconds == minutes * 60,
                          onSelected: _isSaving
                              ? null
                              : (_) {
                                  HapticFeedback.selectionClick();
                                  setState(() {
                                    _durationSeconds = minutes * 60;
                                    _errorText = null;
                                  });
                                },
                        ),
                      OutlinedButton.icon(
                        onPressed: _isSaving ? null : _pickCustomDuration,
                        icon: const Icon(Icons.tune_rounded, size: 16),
                        label: const Text('自定义'),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 36),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          shape: const StadiumBorder(),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '已选时长：${TimeFormatter.formatDurationChinese(_durationSeconds)}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    '标签（可选）',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _availableTags.map((tag) {
                      final selected = _selectedTags.contains(tag);
                      return FilterChip(
                        label: Text(tag),
                        selected: selected,
                        selectedColor: palette.accentSoft,
                        checkmarkColor: palette.accentStrong,
                        labelStyle: TextStyle(
                          color: selected
                              ? palette.accentStrong
                              : palette.muted,
                          fontWeight: FontWeight.w700,
                        ),
                        onSelected: (checked) {
                          HapticFeedback.selectionClick();
                          setState(() {
                            if (checked) {
                              if (!_selectedTags.contains(tag)) {
                                _selectedTags.add(tag);
                              }
                            } else {
                              _selectedTags.remove(tag);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _tagController,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _addTagFromInput(),
                    decoration: InputDecoration(
                      hintText: '新增标签后回车或点击添加',
                      isDense: true,
                      suffixIcon: IconButton(
                        tooltip: '添加标签',
                        onPressed: _addTagFromInput,
                        icon: const Icon(Icons.add_rounded),
                      ),
                    ),
                  ),
                  if (_errorText != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _errorText!,
                      style: TextStyle(
                        color: palette.danger,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
