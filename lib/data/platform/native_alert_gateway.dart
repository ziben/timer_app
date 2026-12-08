import '../../services/alert_service.dart';

/// 平台提醒与通知网关抽象，隔离原生 MethodChannel 调用细节。
class NativeAlertGateway {
  const NativeAlertGateway();

  Future<void> playCountdownAlarm({
    String? soundUri,
    int durationSeconds = 10,
    String title = '倒计时结束',
    String body = '本次专注已完成',
    bool showNotification = false,
    bool xiaomiIslandEnabled = true,
  }) =>
      AlertService.playCountdownAlarm(
        soundUri: soundUri,
        durationSeconds: durationSeconds,
        title: title,
        body: body,
        showNotification: showNotification,
        xiaomiIslandEnabled: xiaomiIslandEnabled,
      );

  Future<void> stopCountdownAlarm() => AlertService.stopCountdownAlarm();

  Future<({bool isRinging, int remainingSeconds})> getAlarmState() =>
      AlertService.getAlarmState();

  Future<void> updateOngoingNotification(OngoingTimerNotificationState state) =>
      AlertService.updateOngoingNotification(state);

  Future<void> cancelOngoingNotification() =>
      AlertService.cancelOngoingNotification();

  Future<void> setKeepScreenOn(bool enabled) =>
      AlertService.setKeepScreenOn(enabled);

  Future<void> scheduleCountdownNotification(
    DateTime triggerAt, {
    String title = '倒计时结束',
    String body = '本次专注已完成，点击查看记录',
    String? soundUri,
    bool xiaomiIslandEnabled = true,
    bool notificationEnabled = true,
    int alarmDurationSeconds = 10,
  }) =>
      AlertService.scheduleCountdownNotification(
        triggerAt,
        title: title,
        body: body,
        soundUri: soundUri,
        xiaomiIslandEnabled: xiaomiIslandEnabled,
        notificationEnabled: notificationEnabled,
        alarmDurationSeconds: alarmDurationSeconds,
      );

  Future<void> cancelCountdownNotification() =>
      AlertService.cancelCountdownNotification();

  Future<PickSoundResult> pickSystemRingtone({String? currentUri}) =>
      AlertService.pickSystemRingtone(currentUri: currentUri);

  Future<PickSoundResult> pickAudioFile() => AlertService.pickAudioFile();

  Future<IslandSupportInfo> getDeviceIslandSupport() =>
      AlertService.getDeviceIslandSupport();
}
