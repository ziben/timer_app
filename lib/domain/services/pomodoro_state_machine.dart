/// 番茄钟与常驻通知文案生成纯逻辑。
class PomodoroStateMachine {
  const PomodoroStateMachine._();

  static String notificationTitle({
    required bool isBreakPhase,
    required bool isRunning,
    required bool isCountdown,
    required bool pomodoroEnabled,
    required int completedCycles,
  }) {
    if (isBreakPhase) {
      return isRunning ? '短休息进行中' : '休息已暂停';
    }
    if (isCountdown) {
      if (!isRunning) return '倒计时已暂停';
      return pomodoroEnabled ? '专注 · 第 ${completedCycles + 1} 轮' : '倒计时专注中';
    }
    return isRunning ? '正计时进行中' : '正计时已暂停';
  }

  static String notificationSubtitle({
    required List<String> tags,
    required bool isRunning,
    required bool isBreakPhase,
  }) {
    if (tags.isNotEmpty) {
      return tags.join(' · ');
    }
    if (!isRunning) return '';
    if (isBreakPhase) return '放松片刻，准备下一轮';
    return '点击返回查看详情';
  }
}
