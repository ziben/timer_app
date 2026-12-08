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

  String _formatCountdown(Duration duration) {
    final hours = duration.inHours.toString().padLeft(2, '0');
    final minutes = (duration.inMinutes % 60).toString().padLeft(2, '0');
    final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
    return '$hours:$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final animDuration =
        reduceMotion ? Duration.zero : const Duration(milliseconds: 220);

    return Selector<
        TimerProvider,
        ({
          bool locked,
          bool isCountdown,
          int durationSeconds,
          bool pomodoroEnabled,
          int breakDurationSeconds,
          bool autoStartNextPhase,
        })>(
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
                  child: AnimatedOpacity(
                    duration: animDuration,
                    opacity: state.locked ? 0 : 1,
                    child: InstrumentCard(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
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
                                style: const ButtonStyle(
                                  visualDensity: VisualDensity.compact,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                              ),
                            ],
                          ),
                          if (state.isCountdown) ...[
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                for (final minutes in _durations)
                                  ChoiceChip(
                                    label: Text('$minutes 分钟'),
                                    selected:
                                        state.durationSeconds == minutes * 60,
                                    onSelected: state.locked
                                        ? null
                                        : (_) {
                                            AppHaptics.selection();
                                            timerProvider.setCountdownDuration(
                                              minutes * 60,
                                            );
                                          },
                                  ),
                                OutlinedButton.icon(
                                  onPressed: state.locked
                                      ? null
                                      : () {
                                          AppHaptics.selection();
                                          onPickCustomDuration(timerProvider);
                                        },
                                  icon:
                                      const Icon(Icons.tune_rounded, size: 17),
                                  label: const Text('自定义时长'),
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(0, 36),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                    ),
                                    shape: const StadiumBorder(),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '当前时长 ${_formatCountdown(Duration(seconds: state.durationSeconds))}',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            const SizedBox(height: 10),
                            Divider(height: 1, color: palette.line),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Text(
                                  '番茄循环',
                                  style: Theme.of(context).textTheme.labelLarge,
                                ),
                                if (state.pomodoroEnabled) ...[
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
                                      '休息 ${state.breakDurationSeconds ~/ 60} 分钟',
                                      style: TextStyle(
                                        color: palette.accentStrong,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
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
                          const SizedBox(height: 10),
                          Divider(height: 1, color: palette.line),
                          const SizedBox(height: 4),
                          Selector<TimerProvider,
                              ({bool enabled, String soundName})>(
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
                                    horizontal: 4,
                                    vertical: 8,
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
                ),
        );
      },
    );
  }
}
