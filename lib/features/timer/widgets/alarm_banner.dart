import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/design_system/app_feedback.dart';
import '../../../providers/timer_provider.dart';
import '../../../theme/app_theme.dart';

/// 闹钟响铃倒计时横幅，支持一键停止。
class AlarmBanner extends StatelessWidget {
  const AlarmBanner({
    super.key,
    required this.reduceMotion,
  });

  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Selector<TimerProvider, ({bool isRinging, int remaining})>(
      selector: (_, p) => (
        isRinging: p.isAlarmRinging,
        remaining: p.alarmRemainingSeconds,
      ),
      builder: (context, alarmState, _) {
        final duration =
            reduceMotion ? Duration.zero : const Duration(milliseconds: 220);
        return AnimatedSize(
          duration: duration,
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: !alarmState.isRinging
              ? const SizedBox(width: double.infinity, height: 0)
              : Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                    decoration: BoxDecoration(
                      color: palette.dangerSoft,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: palette.danger.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.notifications_active_rounded,
                          color: palette.danger,
                          size: 22,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '闹钟响铃中',
                                style: TextStyle(
                                  color: palette.ink,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${alarmState.remaining}s 后自动停止',
                                style: TextStyle(
                                  color: palette.danger,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: () {
                            AppHaptics.light();
                            context.read<TimerProvider>().stopAlarm();
                          },
                          style: FilledButton.styleFrom(
                            backgroundColor: palette.danger,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(0, 38),
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            shape: const StadiumBorder(),
                          ),
                          child: const Text(
                            '停止',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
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
