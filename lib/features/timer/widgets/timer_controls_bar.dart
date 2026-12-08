import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/design_system/app_feedback.dart';
import '../../../core/design_system/app_dialog.dart';
import '../../../core/design_system/app_surfaces.dart';
import '../../../providers/timer_provider.dart';
import '../../../theme/app_theme.dart';

/// 计时器核心操作栏：开始/暂停/继续、停止并保存/跳过休息、重置。
class TimerControlsBar extends StatelessWidget {
  const TimerControlsBar({
    super.key,
    required this.onStopPressed,
    required this.onResetPressed,
  });

  final Future<void> Function(TimerProvider timerProvider) onStopPressed;
  final VoidCallback onResetPressed;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Selector<
        TimerProvider,
        ({
          bool isRunning,
          bool hasStarted,
          bool hasElapsed,
          bool isBreakPhase,
        })>(
      selector: (_, p) => (
        isRunning: p.isRunning,
        hasStarted: p.startTime != null,
        hasElapsed: p.elapsedSeconds > 0,
        isBreakPhase: p.isBreakPhase,
      ),
      builder: (context, state, _) {
        final timerProvider = context.read<TimerProvider>();
        final VoidCallback startAction = state.isRunning
            ? () {
                AppHaptics.selection();
                timerProvider.pauseTimer();
              }
            : !state.hasStarted
                ? () {
                    AppHaptics.selection();
                    timerProvider.startTimer();
                  }
                : () {
                    AppHaptics.selection();
                    timerProvider.resumeTimer();
                  };

        final startLabel = state.isRunning
            ? '暂停'
            : !state.hasStarted
                ? (state.isBreakPhase ? '开始休息' : '开始计时')
                : (state.isBreakPhase ? '继续休息' : '继续计时');
        final startIcon =
            state.isRunning ? Icons.pause_rounded : Icons.play_arrow_rounded;

        if (state.isBreakPhase) {
          return Wrap(
            alignment: WrapAlignment.center,
            spacing: 10,
            runSpacing: 10,
            children: [
              TactileButton(
                label: startLabel,
                icon: startIcon,
                onPressed: startAction,
                backgroundColor:
                    state.isRunning ? palette.warmSoft : palette.accent,
                foregroundColor: state.isRunning ? palette.ink : Colors.white,
                isPrimary: !state.isRunning,
              ),
              TactileButton(
                label: '跳过休息',
                icon: Icons.skip_next_rounded,
                onPressed: () {
                  AppHaptics.selection();
                  timerProvider.skipBreak();
                },
                backgroundColor: palette.accentSoft,
                foregroundColor: palette.accentStrong,
              ),
              TactileIconButton(
                icon: Icons.restart_alt_rounded,
                tooltip: '结束循环',
                onPressed: () async {
                  final confirmed = await AppDialog.confirm(
                    context,
                    icon: Icons.stop_circle_outlined,
                    title: '结束番茄循环？',
                    message: '将停止当前休息并回到初始状态，已保存的记录不受影响。',
                    confirmLabel: '结束循环',
                    destructive: true,
                  );
                  if (!confirmed) return;
                  timerProvider.resetTimer();
                  onResetPressed();
                },
              ),
            ],
          );
        }

        return Wrap(
          alignment: WrapAlignment.center,
          spacing: 10,
          runSpacing: 10,
          children: [
            TactileButton(
              label: startLabel,
              icon: startIcon,
              onPressed: startAction,
              backgroundColor:
                  state.isRunning ? palette.warmSoft : palette.accent,
              foregroundColor: state.isRunning ? palette.ink : Colors.white,
              isPrimary: !state.isRunning,
            ),
            TactileButton(
              label: '停止并保存',
              icon: Icons.stop_rounded,
              onPressed:
                  !state.hasStarted ? null : () => onStopPressed(timerProvider),
              backgroundColor: palette.dangerSoft,
              foregroundColor: palette.danger,
              borderColor: palette.danger.withValues(alpha: 0.25),
            ),
            TactileIconButton(
              icon: Icons.restart_alt_rounded,
              tooltip: '重置当前计时',
              onPressed: (state.hasElapsed && !state.isRunning)
                  ? () async {
                      final confirmed = await AppDialog.confirm(
                        context,
                        icon: Icons.restart_alt_rounded,
                        title: '重置当前计时？',
                        message: '本次计时尚未保存，重置后将丢失。想保留请选择“停止并保存”。',
                        confirmLabel: '重置',
                        destructive: true,
                      );
                      if (!confirmed) return;
                      timerProvider.resetTimer();
                      onResetPressed();
                    }
                  : null,
            ),
          ],
        );
      },
    );
  }
}
