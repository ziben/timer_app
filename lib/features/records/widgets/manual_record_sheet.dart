import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../core/design_system/app_feedback.dart';
import '../../../core/design_system/app_surfaces.dart';
import '../../../providers/records_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/time_formatter.dart';

class ManualRecordSheet extends StatefulWidget {
  const ManualRecordSheet({
    super.key,
    required this.recordsProvider,
    required this.availableTags,
  });

  final RecordsProvider recordsProvider;
  final List<String> availableTags;

  @override
  State<ManualRecordSheet> createState() => _ManualRecordSheetState();
}

class _ManualRecordSheetState extends State<ManualRecordSheet> {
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
    AppHaptics.selection();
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
    AppHaptics.selection();
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
    );
    if (picked != null && mounted) {
      setState(() => _selectedTime = picked);
    }
  }

  Future<void> _pickCustomDuration() async {
    AppHaptics.selection();
    var tempDuration = Duration(seconds: _durationSeconds);
    final result = await showModalBottomSheet<Duration>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: FrostedChromeBar(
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

    AppHaptics.selection();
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
          child: FrostedChromeBar(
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
                                  AppHaptics.selection();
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
                          AppHaptics.selection();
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
