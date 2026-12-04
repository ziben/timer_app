import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// 播放倒计时结束提醒、控制屏幕常亮及后台通知预约。
class AlertService {
  static const MethodChannel _channel = MethodChannel('timer_app/alert');

  static Future<void> playCountdownFinished() async {
    try {
      await _channel.invokeMethod<void>('playCountdownFinished');
    } on MissingPluginException {
      await SystemSound.play(SystemSoundType.alert);
    } on PlatformException catch (error) {
      debugPrint('播放提醒音失败: ${error.message}');
      await SystemSound.play(SystemSoundType.alert);
    }
    await HapticFeedback.heavyImpact();
  }

  static Future<void> setKeepScreenOn(bool enabled) async {
    try {
      await _channel.invokeMethod<void>(
        'setKeepScreenOn',
        {'enabled': enabled},
      );
    } on MissingPluginException {
      // 非 Android 端或测试环境静默忽略
    } on PlatformException catch (error) {
      debugPrint('设置屏幕常亮失败: ${error.message}');
    }
  }

  static Future<void> scheduleCountdownNotification(
    DateTime triggerAt, {
    String title = '倒计时结束',
    String body = '本次专注已完成，点击查看记录',
  }) async {
    try {
      await _channel.invokeMethod<void>(
        'scheduleCountdownNotification',
        {
          'triggerAtMillis': triggerAt.millisecondsSinceEpoch,
          'title': title,
          'body': body,
        },
      );
    } on MissingPluginException {
      // 非 Android 端或测试环境静默忽略
    } on PlatformException catch (error) {
      debugPrint('预约后台通知失败: ${error.message}');
    }
  }

  static Future<void> cancelCountdownNotification() async {
    try {
      await _channel.invokeMethod<void>('cancelCountdownNotification');
    } on MissingPluginException {
      // 非 Android 端或测试环境静默忽略
    } on PlatformException catch (error) {
      debugPrint('取消后台通知失败: ${error.message}');
    }
  }
}
