import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/timer_record.dart';
import '../providers/records_provider.dart';
import '../providers/timer_provider.dart';
import '../theme/app_theme.dart';
import '../utils/time_formatter.dart';
import '../widgets/liquid_glass.dart';

class TimerScreen extends StatefulWidget {
  const TimerScreen({super.key});

  @override
  State<TimerScreen> createState() => _TimerScreenState();
}

class _TimerScreenState extends State<TimerScreen> with WidgetsBindingObserver {
  final TextEditingController _tagController = TextEditingController();
  StreamSubscription<bool>? _countdownSubscription;

  bool _isAddingTag = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _countdownSubscription = context
        .read<TimerProvider>()
        .countdownCompleted
        .listen(_handleCountdownCompleted);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _countdownSubscription?.cancel();
    _tagController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      context.read<TimerProvider>().syncWithClock();
    }
  }

  Future<void> _handleCountdownCompleted(bool saved) async {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 104),
          content: Text(saved ? '倒计时结束，记录已保存' : '倒计时结束，记录保存失败'),
        ),
      );
  }

  Future<void> _loadTodayRecords() async {
    await context.read<RecordsProvider>().loadTodayRecords();
  }

  void _addCustomTag(TimerProvider timerProvider) {
    final value = _tagController.text.trim();
    if (value.isNotEmpty && !timerProvider.tags.contains(value)) {
      timerProvider.setTags([...timerProvider.tags, value]);
    }
    _tagController.clear();
    setState(() => _isAddingTag = false);
  }

  Future<void> _stopTimer(TimerProvider timerProvider) async {
    final saved = await timerProvider.stopTimer();
    if (!mounted) return;
    if (!saved && timerProvider.errorMessage == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            behavior: SnackBarBehavior.floating,
            margin: EdgeInsets.fromLTRB(16, 0, 16, 104),
            content: Text('计时不足 1 秒，未保存记录'),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(child: _buildTopBar()),
          SliverToBoxAdapter(child: _buildTimerContent()),
          SliverToBoxAdapter(
            child: Selector<TimerProvider, String?>(
              selector: (_, p) => p.errorMessage,
              builder: (context, error, _) {
                if (error == null) return const SizedBox.shrink();
                return _buildErrorMessage(
                  error,
                  () => context.read<TimerProvider>().clearError(),
                );
              },
            ),
          ),
          SliverToBoxAdapter(
            child: Selector<RecordsProvider, String?>(
              selector: (_, p) => p.todayError,
              builder: (context, error, _) {
                if (error == null) return const SizedBox.shrink();
                return _buildErrorMessage(
                  error,
                  () => context.read<RecordsProvider>().clearTodayError(),
                );
              },
            ),
          ),
          SliverToBoxAdapter(child: _buildRecordsHeader()),
          _buildRecordsList(),
          const SliverPadding(
            padding: EdgeInsets.only(bottom: 120),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar() {
    final dateLabel = DateFormat(
      'M月d日 EEEE',
      'zh_CN',
    ).format(DateTime.now());

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
        child: LiquidGlassSurface(
          borderRadius: BorderRadius.circular(26),
          padding: const EdgeInsets.fromLTRB(18, 9, 8, 9),
          semanticLabel: '计时器工具栏',
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '今天',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      dateLabel,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
              GlassIconButton(
                icon: Icons.refresh_rounded,
                tooltip: '刷新今日记录',
                onPressed: _loadTodayRecords,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTimerContent() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
      child: Column(
        children: [
          Selector<TimerProvider, ({bool locked, bool isCountdown, int durationSeconds})>(
            selector: (_, p) => (
              locked: p.isRunning || p.startTime != null,
              isCountdown: p.isCountdown,
              durationSeconds: p.countdownDurationSeconds,
            ),
            builder: (context, _, __) =>
                _buildTimerModeControls(context.read<TimerProvider>()),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(22, 28, 22, 22),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(30),
              border: Border.all(color: AppColors.line),
              boxShadow: [
                BoxShadow(
                  color: AppColors.ink.withValues(alpha: 0.06),
                  blurRadius: 28,
                  offset: const Offset(0, 14),
                ),
              ],
            ),
            child: Column(
              children: [
                Selector<TimerProvider, ({String formattedTime, bool isCountdown})>(
                  selector: (_, p) => (
                    formattedTime: p.formattedTime,
                    isCountdown: p.isCountdown,
                  ),
                  builder: (_, data, __) => Text(
                    data.formattedTime,
                    semanticsLabel: data.isCountdown
                        ? '剩余 ${data.formattedTime}'
                        : '已计时 ${data.formattedTime}',
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: 64,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -2,
                      height: 1,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Selector<TimerProvider, ({bool isRunning, bool hasStarted})>(
                  selector: (_, p) => (
                    isRunning: p.isRunning,
                    hasStarted: p.startTime != null,
                  ),
                  builder: (_, state, __) {
                    final status = state.isRunning
                        ? '正在专注'
                        : state.hasStarted
                            ? '已暂停'
                            : '准备开始';
                    final statusColor = state.isRunning
                        ? AppColors.success
                        : state.hasStarted
                            ? AppColors.warm
                            : AppColors.muted;

                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: statusColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 7),
                          Text(
                            status,
                            style: TextStyle(
                              color: statusColor,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(height: 24),
                Selector<TimerProvider, ({bool isRunning, bool hasStarted, bool hasElapsed})>(
                  selector: (_, p) => (
                    isRunning: p.isRunning,
                    hasStarted: p.startTime != null,
                    hasElapsed: p.elapsedSeconds > 0,
                  ),
                  builder: (context, _, __) =>
                      _buildControlButtons(context.read<TimerProvider>()),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Selector<TimerProvider, List<String>>(
            selector: (_, p) => p.tags,
            builder: (context, _, __) =>
                _buildTagSection(context.read<TimerProvider>()),
          ),
        ],
      ),
    );
  }

  Widget _buildTimerModeControls(TimerProvider timerProvider) {
    final locked = timerProvider.isRunning || timerProvider.startTime != null;
    final durations = <int>[1, 2, 5, 25];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.76),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '计时方式',
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const Spacer(),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment<bool>(
                    value: false,
                    label: Text('正计时'),
                    icon: Icon(Icons.timer_outlined, size: 16),
                  ),
                  ButtonSegment<bool>(
                    value: true,
                    label: Text('倒计时'),
                    icon: Icon(Icons.hourglass_bottom_rounded, size: 16),
                  ),
                ],
                selected: {timerProvider.isCountdown},
                onSelectionChanged: locked
                    ? null
                    : (selection) {
                        timerProvider.setCountdownMode(selection.first);
                      },
                style: const ButtonStyle(
                  visualDensity: VisualDensity.compact,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ],
          ),
          if (timerProvider.isCountdown) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final minutes in durations)
                  ChoiceChip(
                    label: Text('$minutes 分钟'),
                    selected:
                        timerProvider.countdownDurationSeconds == minutes * 60,
                    onSelected: locked
                        ? null
                        : (_) =>
                            timerProvider.setCountdownDuration(minutes * 60),
                  ),
                OutlinedButton.icon(
                  onPressed:
                      locked ? null : () => _showCountdownPicker(timerProvider),
                  icon: const Icon(Icons.tune_rounded, size: 17),
                  label: const Text('自定义时长'),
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
              '当前时长 ${_formatCountdown(timerProvider.countdownDuration)}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _showCountdownPicker(TimerProvider timerProvider) async {
    var selectedDuration = timerProvider.countdownDuration;
    final result = await showModalBottomSheet<Duration>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: LiquidGlassSurface(
              borderRadius: BorderRadius.circular(30),
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 12),
              semanticLabel: '自定义倒计时',
              child: StatefulBuilder(
                builder: (context, setModalState) {
                  return Column(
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
                                Navigator.of(context).pop(selectedDuration),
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
                          initialTimerDuration: selectedDuration,
                          onTimerDurationChanged: (duration) {
                            setModalState(() {
                              selectedDuration = duration;
                            });
                          },
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        );
      },
    );

    if (!mounted || result == null) return;
    timerProvider.setCountdownDurationParts(
      hours: result.inHours,
      minutes: result.inMinutes % 60,
      seconds: result.inSeconds % 60,
    );
  }

  String _formatCountdown(Duration duration) {
    final hours = duration.inHours.toString().padLeft(2, '0');
    final minutes = (duration.inMinutes % 60).toString().padLeft(2, '0');
    final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
    return '$hours:$minutes:$seconds';
  }

  Widget _buildControlButtons(TimerProvider timerProvider) {
    final startAction = timerProvider.isRunning
        ? () => timerProvider.pauseTimer()
        : timerProvider.startTime == null
            ? () => timerProvider.startTimer()
            : () => timerProvider.resumeTimer();
    final startLabel = timerProvider.isRunning
        ? '暂停'
        : timerProvider.startTime == null
            ? '开始计时'
            : '继续计时';
    final startIcon = timerProvider.isRunning
        ? Icons.pause_rounded
        : Icons.play_arrow_rounded;

    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 10,
      runSpacing: 10,
      children: [
        GlassActionButton(
          label: startLabel,
          icon: startIcon,
          onPressed: startAction,
          tint: timerProvider.isRunning
              ? AppColors.warmSoft
              : AppColors.accentSoft,
          foregroundColor:
              timerProvider.isRunning ? AppColors.ink : AppColors.accentStrong,
          isPrimary: true,
        ),
        GlassActionButton(
          label: '停止并保存',
          icon: Icons.stop_rounded,
          onPressed: timerProvider.startTime == null
              ? null
              : () => _stopTimer(timerProvider),
          tint: AppColors.dangerSoft,
          foregroundColor: AppColors.danger,
        ),
        GlassIconButton(
          icon: Icons.restart_alt_rounded,
          tooltip: '重置当前计时',
          onPressed:
              timerProvider.elapsedSeconds > 0 && !timerProvider.isRunning
                  ? () {
                      timerProvider.resetTimer();
                      _tagController.clear();
                    }
                  : null,
          tint: AppColors.surface,
        ),
      ],
    );
  }

  Widget _buildTagSection(TimerProvider timerProvider) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  '这段时间做什么？',
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                '可选',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
          if (timerProvider.tags.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: timerProvider.tags
                  .map(
                    (tag) => InputChip(
                      label: Text(tag),
                      onDeleted: () {
                        final tags = List<String>.from(timerProvider.tags)
                          ..remove(tag);
                        timerProvider.setTags(tags);
                      },
                      backgroundColor: AppColors.accentSoft,
                      deleteIconColor: AppColors.accentStrong,
                      labelStyle: const TextStyle(
                        color: AppColors.accentStrong,
                        fontWeight: FontWeight.w700,
                      ),
                      side: BorderSide.none,
                    ),
                  )
                  .toList(),
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ...timerProvider.presetTags
                  .where((tag) => !timerProvider.tags.contains(tag))
                  .map(
                    (tag) => FilterChip(
                      label: Text(tag),
                      selected: false,
                      onSelected: (_) {
                        timerProvider.setTags([...timerProvider.tags, tag]);
                      },
                      backgroundColor: AppColors.canvas,
                      side: const BorderSide(color: AppColors.line),
                      labelStyle: const TextStyle(
                        color: AppColors.muted,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              if (_isAddingTag)
                SizedBox(
                  width: 170,
                  child: TextField(
                    controller: _tagController,
                    autofocus: true,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _addCustomTag(timerProvider),
                    decoration: InputDecoration(
                      hintText: '输入标签',
                      isDense: true,
                      suffixIcon: IconButton(
                        tooltip: '完成',
                        onPressed: () => _addCustomTag(timerProvider),
                        icon: const Icon(Icons.check_rounded),
                      ),
                    ),
                  ),
                )
              else
                GlassActionButton(
                  label: '自定义标签',
                  icon: Icons.add_rounded,
                  onPressed: () => setState(() => _isAddingTag = true),
                  tint: AppColors.surface,
                  foregroundColor: AppColors.accentStrong,
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildErrorMessage(String message, VoidCallback onDismiss) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.dangerSoft,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.danger.withValues(alpha: 0.25)),
        ),
        child: Row(
          children: [
            const Icon(Icons.error_outline_rounded, color: AppColors.danger),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  color: AppColors.danger,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            IconButton(
              tooltip: '关闭提示',
              onPressed: onDismiss,
              icon: const Icon(Icons.close_rounded, color: AppColors.danger),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecordsHeader() {
    return Consumer<RecordsProvider>(
      builder: (context, recordsProvider, _) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  '今天的记录',
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              if (!recordsProvider.isLoadingToday)
                Text(
                  '${recordsProvider.todayRecords.length} 次',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildRecordsList() {
    return Consumer<RecordsProvider>(
      builder: (context, recordsProvider, _) {
        if (recordsProvider.isLoadingToday) {
          return const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(28),
              child: Center(child: CircularProgressIndicator()),
            ),
          );
        }

        final todayRecords = recordsProvider.todayRecords;
        if (todayRecords.isEmpty) {
          return const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Text(
                '完成第一次计时后，记录会显示在这里。',
                style: TextStyle(
                  color: AppColors.muted,
                  fontSize: 15,
                ),
              ),
            ),
          );
        }

        return SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverList.builder(
            itemCount: todayRecords.length,
            itemBuilder: (context, index) {
              return _buildRecordCard(todayRecords[index]);
            },
          ),
        );
      },
    );
  }

  Widget _buildRecordCard(TimerRecord record) {
    final durationColor =
        record.duration >= 15 ? AppColors.success : AppColors.warm;
    final durationBackground =
        record.duration >= 15 ? AppColors.successSoft : AppColors.warmSoft;
    final endTime = record.endTime == null
        ? '进行中'
        : TimeFormatter.formatTime(record.endTime!);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AppColors.accentSoft,
              borderRadius: BorderRadius.circular(15),
            ),
            child: const Icon(
              Icons.timelapse_rounded,
              color: AppColors.accentStrong,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${TimeFormatter.formatTime(record.startTime)} — $endTime',
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontWeight: FontWeight.w800,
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
              ),
            ),
          ),
        ],
      ),
    );
  }
}
