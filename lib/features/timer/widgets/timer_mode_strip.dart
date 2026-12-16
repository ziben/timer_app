import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/design_system/app_feedback.dart';
import '../../../core/design_system/app_surfaces.dart';
import '../../../providers/timer_provider.dart';
import '../../../theme/app_theme.dart';

/// 计时模式、预设时长、番茄循环与提醒入口面板（计时开始后平滑折叠）。
class TimerModeStrip extends StatelessWidget {
  const TimerModeStrip({
    super.key,
    required this.onPickCustomDuration,
    required this.onOpenAlertSettings,
  });

  final Future<void> Function(TimerProvider timerProvider) onPickCustomDuration;
  final Future<void> Function(TimerProvider timerProvider) onOpenAlertSettings;

  static const _durations = <int>[1, 2, 5, 25, 45];
  static const _breakDurations = <int>[3, 5, 10, 15];

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final animDuration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 220);

    return Selector<
      TimerProvider,
      ({
        bool locked,
        bool isCountdown,
        int durationSeconds,
        bool pomodoroEnabled,
        int breakDurationSeconds,
        bool autoStartNextPhase,
      })
    >(
      selector: (_, p) => (
        locked: p.isRunning || p.startTime != null || p.isBreakPhase,
        isCountdown: p.isCountdown,
        durationSeconds: p.countdownDurationSeconds,
        pomodoroEnabled: p.pomodoroEnabled,
        breakDurationSeconds: p.breakDurationSeconds,
        autoStartNextPhase: p.autoStartNextPhase,
      ),
      builder: (context, state, _) {
        final timerProvider = context.read<TimerProvider>();
        return AnimatedSize(
          duration: animDuration,
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: state.locked
              ? const SizedBox(width: double.infinity, height: 0)
              : Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: InstrumentCard(
                    padding: const EdgeInsets.fromLTRB(10, 10, 10, 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SegmentedButton<bool>(
                          expandedInsets: EdgeInsets.zero,
                          showSelectedIcon: false,
                          segments: const [
                            ButtonSegment<bool>(
                              value: false,
                              label: Text('正计时'),
                              icon: Icon(Icons.timer_outlined, size: 16),
                            ),
                            ButtonSegment<bool>(
                              value: true,
                              label: Text('倒计时'),
                              icon: Icon(
                                Icons.hourglass_bottom_rounded,
                                size: 16,
                              ),
                            ),
                          ],
                          selected: {state.isCountdown},
                          onSelectionChanged: state.locked
                              ? null
                              : (selection) {
                                  AppHaptics.selection();
                                  timerProvider.setCountdownMode(
                                    selection.first,
                                  );
                                },
                          style: SegmentedButton.styleFrom(
                            selectedBackgroundColor: AppColors.accent,
                            selectedForegroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                          ),
                        ),
                        if (state.isCountdown) ...[
                          const SizedBox(height: 12),
                          _DurationPresetGrid(
                            presets: _durations,
                            durationSeconds: state.durationSeconds,
                            enabled: !state.locked,
                            onSelectPreset: (minutes) {
                              AppHaptics.selection();
                              timerProvider.setCountdownDuration(minutes * 60);
                            },
                            onPickCustom: () {
                              AppHaptics.selection();
                              onPickCustomDuration(timerProvider);
                            },
                          ),
                          const SizedBox(height: 12),
                          Divider(height: 1, color: palette.line),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Text(
                                '番茄循环',
                                style: Theme.of(context).textTheme.labelLarge,
                              ),
                              const Spacer(),
                              Switch.adaptive(
                                value: state.pomodoroEnabled,
                                onChanged: state.locked
                                    ? null
                                    : (enabled) {
                                        AppHaptics.selection();
                                        timerProvider.setPomodoroEnabled(
                                          enabled,
                                        );
                                      },
                              ),
                            ],
                          ),
                          if (state.pomodoroEnabled) ...[
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                for (final minutes in _breakDurations)
                                  ChoiceChip(
                                    label: Text('休 $minutes 分'),
                                    selected:
                                        state.breakDurationSeconds ~/ 60 ==
                                        minutes,
                                    onSelected: state.locked
                                        ? null
                                        : (_) {
                                            AppHaptics.selection();
                                            timerProvider
                                                .setBreakDurationMinutes(
                                                  minutes,
                                                );
                                          },
                                  ),
                                FilterChip(
                                  label: const Text('自动衔接下一轮'),
                                  selected: state.autoStartNextPhase,
                                  onSelected: state.locked
                                      ? null
                                      : (checked) {
                                          AppHaptics.selection();
                                          timerProvider.setAutoStartNextPhase(
                                            checked,
                                          );
                                        },
                                ),
                              ],
                            ),
                          ],
                        ],
                        const SizedBox(height: 2),
                        Selector<
                          TimerProvider,
                          ({bool enabled, String soundName})
                        >(
                          selector: (_, p) => (
                            enabled: p.notificationEnabled,
                            soundName: p.alarmSoundName,
                          ),
                          builder: (context, alertInfo, _) {
                            return InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: state.locked
                                  ? null
                                  : () => onOpenAlertSettings(timerProvider),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 13,
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      alertInfo.enabled
                                          ? Icons.notifications_active_outlined
                                          : Icons.notifications_off_outlined,
                                      size: 18,
                                      color: alertInfo.enabled
                                          ? palette.accentStrong
                                          : palette.muted,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      '提醒与通知',
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelLarge,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        alertInfo.soundName,
                                        textAlign: TextAlign.end,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall,
                                      ),
                                    ),
                                    const SizedBox(width: 2),
                                    Icon(
                                      Icons.chevron_right_rounded,
                                      size: 18,
                                      color: palette.muted,
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
        );
      },
    );
  }
}

/// 倒计时快捷时长：3 列等宽网格，末格为自定义（非预设时长时显示当前值并高亮）。
class _DurationPresetGrid extends StatelessWidget {
  const _DurationPresetGrid({
    required this.presets,
    required this.durationSeconds,
    required this.enabled,
    required this.onSelectPreset,
    required this.onPickCustom,
  });

  final List<int> presets;
  final int durationSeconds;
  final bool enabled;
  final ValueChanged<int> onSelectPreset;
  final VoidCallback onPickCustom;

  static const _columns = 6;
  static const _gap = 6.0;

  String _formatCustom(int seconds) {
    final minutes = seconds ~/ 60;
    final secs = seconds % 60;
    return secs == 0
        ? '$minutes'
        : '$minutes:${secs.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final isPreset = presets.any((m) => m * 60 == durationSeconds);
    final hasCustom = !isPreset && durationSeconds > 0;
    final customValue = _formatCustom(durationSeconds);

    final tiles = <Widget>[
      for (final minutes in presets)
        _DurationTile(
          semanticLabel: '$minutes 分钟',
          selected: durationSeconds == minutes * 60,
          enabled: enabled,
          onTap: () => onSelectPreset(minutes),
          value: Text('$minutes'),
          unit: '分钟',
        ),
      _DurationTile(
        semanticLabel: hasCustom ? '自定义时长，当前 $customValue 分钟' : '自定义时长',
        selected: hasCustom,
        enabled: enabled,
        onTap: onPickCustom,
        value: hasCustom
            ? Text(customValue)
            : const Icon(Icons.tune_rounded, size: 18),
        unit: '自定义',
      ),
    ];

    return Column(
      children: [
        for (var start = 0; start < tiles.length; start += _columns) ...[
          if (start > 0) const SizedBox(height: _gap),
          Row(
            children: [
              for (var i = start; i < start + _columns; i++) ...[
                if (i > start) const SizedBox(width: _gap),
                Expanded(
                  child: i < tiles.length ? tiles[i] : const SizedBox.shrink(),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }
}

class _DurationTile extends StatelessWidget {
  const _DurationTile({
    required this.semanticLabel,
    required this.selected,
    required this.enabled,
    required this.onTap,
    required this.value,
    required this.unit,
  });

  final String semanticLabel;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;
  final Widget value;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final radius = BorderRadius.circular(12);
    final fg = selected ? Colors.white : palette.ink;
    final unitColor = selected
        ? Colors.white.withValues(alpha: 0.82)
        : palette.muted;

    return Semantics(
      button: true,
      enabled: enabled,
      selected: selected,
      label: semanticLabel,
      excludeSemantics: true,
      child: Opacity(
        opacity: enabled ? 1 : 0.5,
        child: Material(
          color: selected ? palette.accent : palette.canvas,
          borderRadius: radius,
          child: InkWell(
            borderRadius: radius,
            onTap: enabled ? onTap : null,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: IconTheme.merge(
                        data: IconThemeData(color: fg),
                        child: DefaultTextStyle.merge(
                          style: TextStyle(
                            color: fg,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            height: 1.05,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                          child: value,
                        ),
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      unit,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: unitColor,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
