import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../core/design_system/app_feedback.dart';
import '../../../core/design_system/app_surfaces.dart';
import '../../../providers/records_provider.dart';
import '../../../providers/timer_provider.dart';
import '../../../services/alert_service.dart';
import '../../../theme/app_theme.dart';

class CountdownPickerSheet extends StatefulWidget {
  const CountdownPickerSheet({
    super.key,
    required this.initialDuration,
  });

  final Duration initialDuration;

  @override
  State<CountdownPickerSheet> createState() => _CountdownPickerSheetState();
}

class _CountdownPickerSheetState extends State<CountdownPickerSheet> {
  late Duration _selectedDuration;

  @override
  void initState() {
    super.initState();
    _selectedDuration = widget.initialDuration;
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: FrostedChromeBar(
          borderRadius: BorderRadius.circular(30),
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 12),
          semanticLabel: '自定义倒计时',
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Text(
                    '自定义倒计时',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () =>
                        Navigator.of(context).pop(_selectedDuration),
                    child: const Text('完成'),
                  ),
                ],
              ),
              Text(
                '上下滑动调整时、分、秒',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 190,
                child: CupertinoTimerPicker(
                  mode: CupertinoTimerPickerMode.hms,
                  initialTimerDuration: _selectedDuration,
                  onTimerDurationChanged: (duration) {
                    setState(() => _selectedDuration = duration);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class DailyGoalSheet extends StatefulWidget {
  const DailyGoalSheet({
    super.key,
    required this.recordsProvider,
  });

  final RecordsProvider recordsProvider;

  @override
  State<DailyGoalSheet> createState() => _DailyGoalSheetState();
}

class _DailyGoalSheetState extends State<DailyGoalSheet> {
  late final TextEditingController _controller;
  late int _selectedMinutes;
  String? _errorText;

  static const _presetMinutes = <int>[30, 60, 90, 120, 180];

  @override
  void initState() {
    super.initState();
    _selectedMinutes = widget.recordsProvider.dailyGoalMinutes;
    _controller = TextEditingController(
      text: _selectedMinutes > 0 ? '$_selectedMinutes' : '',
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final parsed = int.tryParse(_controller.text.trim());
    if (parsed == null || parsed <= 0) {
      setState(() => _errorText = '请输入大于 0 的分钟数');
      return;
    }
    AppHaptics.selection();
    widget.recordsProvider.setDailyGoalMinutes(parsed);
    Navigator.of(context).pop();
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
          child: FrostedChromeBar(
            borderRadius: BorderRadius.circular(30),
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            semanticLabel: '每日专注目标',
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        '每日专注目标',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: () {
                          AppHaptics.selection();
                          widget.recordsProvider.setDailyGoalMinutes(0);
                          Navigator.of(context).pop();
                        },
                        child: const Text('暂不设定'),
                      ),
                      TextButton(
                        onPressed: _save,
                        child: const Text('保存'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _presetMinutes.map((minutes) {
                      return ChoiceChip(
                        label: Text('$minutes 分钟'),
                        selected: _selectedMinutes == minutes,
                        onSelected: (_) {
                          AppHaptics.selection();
                          setState(() {
                            _selectedMinutes = minutes;
                            _controller.text = '$minutes';
                            _errorText = null;
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _controller,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _save(),
                    onChanged: (value) {
                      final parsed = int.tryParse(value.trim());
                      setState(() {
                        _selectedMinutes = parsed ?? 0;
                        _errorText = null;
                      });
                    },
                    decoration: const InputDecoration(
                      hintText: '自定义目标分钟数（例如 45）',
                      suffixText: '分钟',
                      isDense: true,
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

class AlertSettingsSheet extends StatefulWidget {
  const AlertSettingsSheet({
    super.key,
    required this.timerProvider,
  });

  final TimerProvider timerProvider;

  @override
  State<AlertSettingsSheet> createState() => _AlertSettingsSheetState();
}

class _AlertSettingsSheetState extends State<AlertSettingsSheet> {
  IslandSupportInfo? _islandSupport;
  String? _inlineError;
  bool _isPicking = false;

  @override
  void initState() {
    super.initState();
    _loadIslandSupport();
  }

  Future<void> _loadIslandSupport() async {
    final info = await AlertService.getDeviceIslandSupport();
    if (mounted) {
      setState(() => _islandSupport = info);
    }
  }

  Future<void> _pickRingtone() async {
    if (_isPicking) return;
    AppHaptics.selection();
    setState(() {
      _isPicking = true;
      _inlineError = null;
    });
    final res = await AlertService.pickSystemRingtone(
      currentUri: widget.timerProvider.alarmSoundUri,
    );
    if (!mounted) return;
    setState(() => _isPicking = false);
    if (res.errorMessage != null) {
      setState(() => _inlineError = res.errorMessage);
      return;
    }
    if (res.sound != null) {
      widget.timerProvider.setAlarmSound(
        uri: res.sound!.uri,
        name: res.sound!.name,
      );
    }
  }

  Future<void> _pickAudioFile() async {
    if (_isPicking) return;
    AppHaptics.selection();
    setState(() {
      _isPicking = true;
      _inlineError = null;
    });
    final res = await AlertService.pickAudioFile();
    if (!mounted) return;
    setState(() => _isPicking = false);
    if (res.errorMessage != null) {
      setState(() => _inlineError = res.errorMessage);
      return;
    }
    if (res.sound != null) {
      widget.timerProvider.setAlarmSound(
        uri: res.sound!.uri,
        name: res.sound!.name,
      );
    }
  }

  String _islandStatusLabel(IslandSupportInfo? info) {
    if (info == null) return '检测设备支持中';
    if (!info.isXiaomi) return '自动降级系统通知';
    return info.canShowFocus ? '澎湃 OS 已就绪' : '需系统焦点通知权限';
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: FrostedChromeBar(
          borderRadius: BorderRadius.circular(30),
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          semanticLabel: '提醒与通知设置',
          child: AnimatedBuilder(
            animation: widget.timerProvider,
            builder: (context, _) {
              final provider = widget.timerProvider;
              final hasCustomSound = provider.alarmSoundUri != null;

              return SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          '提醒与通知',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const Spacer(),
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text('完成'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '系统通知栏',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        Switch.adaptive(
                          value: provider.notificationEnabled,
                          onChanged: (enabled) {
                            AppHaptics.selection();
                            provider.setNotificationEnabled(enabled);
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '小米灵动岛',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _islandStatusLabel(_islandSupport),
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        Switch.adaptive(
                          value: provider.xiaomiIslandEnabled,
                          onChanged: provider.notificationEnabled
                              ? (enabled) {
                                  AppHaptics.selection();
                                  provider.setXiaomiIslandEnabled(enabled);
                                }
                              : null,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Divider(height: 1, color: palette.line),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Text(
                          '结束闹钟',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: palette.accentSoft,
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            '10 秒自动停止',
                            style: TextStyle(
                              color: palette.accentStrong,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: palette.surface,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: palette.line),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.music_note_rounded,
                            size: 20,
                            color: palette.accentStrong,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              provider.alarmSoundName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: palette.ink,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          TextButton.icon(
                            onPressed: () {
                              AppHaptics.selection();
                              provider.previewAlarmSound();
                            },
                            icon: Icon(
                              provider.isAlarmRinging
                                  ? Icons.stop_rounded
                                  : Icons.play_arrow_rounded,
                              size: 18,
                              color: provider.isAlarmRinging
                                  ? palette.danger
                                  : palette.accentStrong,
                            ),
                            label: Text(
                              provider.isAlarmRinging ? '停止' : '试听',
                              style: TextStyle(
                                color: provider.isAlarmRinging
                                    ? palette.danger
                                    : palette.accentStrong,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _isPicking ? null : _pickRingtone,
                          icon:
                              const Icon(Icons.notifications_rounded, size: 17),
                          label: const Text('系统铃声'),
                          style: OutlinedButton.styleFrom(
                            shape: const StadiumBorder(),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: _isPicking ? null : _pickAudioFile,
                          icon: const Icon(Icons.audio_file_rounded, size: 17),
                          label: const Text('本地音乐'),
                          style: OutlinedButton.styleFrom(
                            shape: const StadiumBorder(),
                          ),
                        ),
                        if (hasCustomSound)
                          TextButton(
                            onPressed: () {
                              AppHaptics.selection();
                              setState(() => _inlineError = null);
                              provider.resetAlarmSound();
                            },
                            child: const Text('恢复默认'),
                          ),
                      ],
                    ),
                    if (_inlineError != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _inlineError!,
                        style: TextStyle(
                          color: palette.danger,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
