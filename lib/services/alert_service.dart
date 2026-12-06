import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

@immutable
class PickedSound {
  const PickedSound({
    required this.uri,
    required this.name,
  });

  final String? uri;
  final String name;
}

@immutable
class PickSoundResult {
  const PickSoundResult({
    required this.supported,
    this.sound,
    this.errorMessage,
  });

  final bool supported;
  final PickedSound? sound;
  final String? errorMessage;
}

@immutable
class IslandSupportInfo {
  const IslandSupportInfo({
    required this.isXiaomi,
    this.hyperOsVersion,
    required this.canShowFocus,
  });

  final bool isXiaomi;
  final String? hyperOsVersion;
  final bool canShowFocus;
}

@immutable
class OngoingTimerNotificationState {
  const OngoingTimerNotificationState({
    required this.title,
    required this.subtitle,
    required this.isRunning,
    required this.isCountdown,
    required this.isBreakPhase,
    required this.baseTimeMillis,
    required this.totalDurationMillis,
    required this.pausedDisplayText,
    required this.xiaomiIslandEnabled,
  });

  final String title;
  final String subtitle;
  final bool isRunning;
  final bool isCountdown;
  final bool isBreakPhase;
  final int baseTimeMillis;
  final int totalDurationMillis;
  final String pausedDisplayText;
  final bool xiaomiIslandEnabled;

  Map<String, Object?> toMap() => {
        'title': title,
        'subtitle': subtitle,
        'isRunning': isRunning,
        'isCountdown': isCountdown,
        'isBreakPhase': isBreakPhase,
        'baseTimeMillis': baseTimeMillis,
        'totalDurationMillis': totalDurationMillis,
        'pausedDisplayText': pausedDisplayText,
        'xiaomiIslandEnabled': xiaomiIslandEnabled,
      };
}

/// 播放倒计时结束闹钟、管理通知栏/小米灵动岛展示、屏幕常亮及后台通知预约。
class AlertService {
  static const MethodChannel _channel = MethodChannel('timer_app/alert');

  static void Function(String action)? _onNotificationAction;
  static void Function(bool isRinging, int remainingSeconds)?
      _onAlarmStateChanged;

  static void setNativeEventHandlers({
    void Function(String action)? onNotificationAction,
    void Function(bool isRinging, int remainingSeconds)? onAlarmStateChanged,
  }) {
    _onNotificationAction = onNotificationAction;
    _onAlarmStateChanged = onAlarmStateChanged;

    if (onNotificationAction == null && onAlarmStateChanged == null) {
      _channel.setMethodCallHandler(null);
      return;
    }

    _channel.setMethodCallHandler((call) async {
      final args = call.arguments;
      if (call.method == 'onNotificationAction' && args is Map) {
        final action = args['action'] as String?;
        if (action != null) {
          _onNotificationAction?.call(action);
        }
      } else if (call.method == 'onAlarmStateChanged' && args is Map) {
        final isRinging = args['isRinging'] as bool? ?? false;
        final remaining = (args['remainingSeconds'] as num?)?.toInt() ?? 0;
        _onAlarmStateChanged?.call(isRinging, remaining);
      }
    });
  }

  static Future<void> playCountdownFinished() async {
    await playCountdownAlarm();
  }

  static Future<void> playCountdownAlarm({
    String? soundUri,
    int durationSeconds = 10,
    String title = '倒计时结束',
    String body = '本次专注已完成',
    bool showNotification = false,
    bool xiaomiIslandEnabled = true,
  }) async {
    try {
      await _channel.invokeMethod<void>(
        'playCountdownAlarm',
        {
          'soundUri': soundUri,
          'durationMs': durationSeconds * 1000,
          'title': title,
          'body': body,
          'showNotification': showNotification,
          'xiaomiIslandEnabled': xiaomiIslandEnabled,
        },
      );
    } on MissingPluginException {
      await SystemSound.play(SystemSoundType.alert);
    } on PlatformException catch (error) {
      debugPrint('播放闹钟失败: ${error.message}');
      await SystemSound.play(SystemSoundType.alert);
    }
    await HapticFeedback.heavyImpact();
  }

  static Future<void> stopCountdownAlarm() async {
    try {
      await _channel.invokeMethod<void>('stopCountdownAlarm');
    } on MissingPluginException {
      // 非 Android 端或测试环境静默忽略
    } on PlatformException catch (error) {
      debugPrint('停止闹钟失败: ${error.message}');
    }
  }

  static Future<({bool isRinging, int remainingSeconds})>
      getAlarmState() async {
    try {
      final result =
          await _channel.invokeMapMethod<String, dynamic>('getAlarmState');
      return (
        isRinging: result?['isRinging'] as bool? ?? false,
        remainingSeconds: (result?['remainingSeconds'] as num?)?.toInt() ?? 0,
      );
    } on MissingPluginException {
      return (isRinging: false, remainingSeconds: 0);
    } on PlatformException catch (error) {
      debugPrint('获取闹钟状态失败: ${error.message}');
      return (isRinging: false, remainingSeconds: 0);
    }
  }

  static Future<void> updateOngoingNotification(
    OngoingTimerNotificationState state,
  ) async {
    try {
      await _channel.invokeMethod<void>(
        'updateOngoingNotification',
        state.toMap(),
      );
    } on MissingPluginException {
      // 非 Android 端或测试环境静默忽略
    } on PlatformException catch (error) {
      debugPrint('更新状态栏通知失败: ${error.message}');
    }
  }

  static Future<void> cancelOngoingNotification() async {
    try {
      await _channel.invokeMethod<void>('cancelOngoingNotification');
    } on MissingPluginException {
      // 非 Android 端或测试环境静默忽略
    } on PlatformException catch (error) {
      debugPrint('取消状态栏通知失败: ${error.message}');
    }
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
    String? soundUri,
    bool xiaomiIslandEnabled = true,
    bool notificationEnabled = true,
    int alarmDurationSeconds = 10,
  }) async {
    try {
      await _channel.invokeMethod<void>(
        'scheduleCountdownNotification',
        {
          'triggerAtMillis': triggerAt.millisecondsSinceEpoch,
          'title': title,
          'body': body,
          'soundUri': soundUri,
          'xiaomiIslandEnabled': xiaomiIslandEnabled,
          'notificationEnabled': notificationEnabled,
          'alarmDurationMs': alarmDurationSeconds * 1000,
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

  static Future<PickSoundResult> pickSystemRingtone({
    String? currentUri,
  }) async {
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'pickSystemRingtone',
        {'currentUri': currentUri},
      );
      if (result == null) {
        return const PickSoundResult(supported: true);
      }
      return PickSoundResult(
        supported: true,
        sound: PickedSound(
          uri: result['uri'] as String?,
          name: (result['name'] as String?) ?? '系统闹钟铃声',
        ),
      );
    } on MissingPluginException {
      return const PickSoundResult(
        supported: false,
        errorMessage: '当前平台暂不支持选择系统铃声',
      );
    } on PlatformException catch (error) {
      return PickSoundResult(
        supported: true,
        errorMessage: error.message ?? '选择系统铃声失败',
      );
    }
  }

  static Future<PickSoundResult> pickAudioFile() async {
    try {
      final result =
          await _channel.invokeMapMethod<String, dynamic>('pickAudioFile');
      if (result == null) {
        return const PickSoundResult(supported: true);
      }
      return PickSoundResult(
        supported: true,
        sound: PickedSound(
          uri: result['uri'] as String?,
          name: (result['name'] as String?) ?? '自定义音频',
        ),
      );
    } on MissingPluginException {
      return const PickSoundResult(
        supported: false,
        errorMessage: '当前平台暂不支持选择本地音频',
      );
    } on PlatformException catch (error) {
      return PickSoundResult(
        supported: true,
        errorMessage: error.message ?? '选择本地音频失败',
      );
    }
  }

  static Future<IslandSupportInfo> getDeviceIslandSupport() async {
    try {
      final result = await _channel
          .invokeMapMethod<String, dynamic>('getDeviceIslandSupport');
      return IslandSupportInfo(
        isXiaomi: result?['isXiaomi'] as bool? ?? false,
        hyperOsVersion: result?['hyperOsVersion'] as String?,
        canShowFocus: result?['canShowFocus'] as bool? ?? false,
      );
    } on MissingPluginException {
      return const IslandSupportInfo(
        isXiaomi: false,
        canShowFocus: false,
      );
    } on PlatformException catch (error) {
      debugPrint('检测小米灵动岛支持失败: ${error.message}');
      return const IslandSupportInfo(
        isXiaomi: false,
        canShowFocus: false,
      );
    }
  }
}
