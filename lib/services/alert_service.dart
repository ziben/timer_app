import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// 播放倒计时结束提醒。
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
}
