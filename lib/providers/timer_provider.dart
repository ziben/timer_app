import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/app_constants.dart';
import '../data/platform/native_alert_gateway.dart';
import '../data/repositories/preferences_repository.dart';
import '../data/repositories/timer_record_repository.dart';
import '../domain/services/pomodoro_state_machine.dart';
import '../models/timer_record.dart';
import '../services/alert_service.dart';
import '../utils/time_formatter.dart';

enum PomodoroPhase { focus, shortBreak }

/// 计时器状态管理类
///
/// 负责管理计时器的完整生命周期，包括：
/// - 启动、暂停、继续、停止计时（1Hz 可见秒通知节流 + 按秒阶跃的独立进度流）
/// - 番茄钟自动循环（专注 ↔ 短休息）与跳过休息
/// - 倒计时进行中动态加时
/// - 偏好设置、常亮状态、通知栏/小米灵动岛实时同步、闹钟播放及自动停止
class TimerProvider extends ChangeNotifier {
  TimerProvider({
    Future<void> Function()? playCountdownAlert,
    Future<void> Function()? stopCountdownAlert,
    VoidCallback? onRecordSaved,
    void Function(TimerRecord record)? onRecordInserted,
    Future<void> Function(bool enabled)? onKeepScreenOnChanged,
    Future<void> Function(DateTime triggerAt)? onScheduleNotification,
    Future<void> Function()? onCancelNotification,
    Future<void> Function(OngoingTimerNotificationState state)?
        onUpdateOngoingNotification,
    Future<void> Function()? onCancelOngoingNotification,
    DateTime Function()? clock,
    Duration alarmAutoStopDuration = const Duration(seconds: 10),
    TimerRecordRepository? recordRepository,
    PreferencesRepository? preferencesRepository,
    NativeAlertGateway? alertGateway,
  })  : _customPlayCountdownAlert = playCountdownAlert,
        _stopCountdownAlert =
            stopCountdownAlert ?? AlertService.stopCountdownAlarm,
        _onRecordSaved = onRecordSaved,
        _onRecordInserted = onRecordInserted,
        _onKeepScreenOnChanged =
            onKeepScreenOnChanged ?? AlertService.setKeepScreenOn,
        _customScheduleNotification = onScheduleNotification,
        _onCancelNotification =
            onCancelNotification ?? AlertService.cancelCountdownNotification,
        _onUpdateOngoingNotification = onUpdateOngoingNotification ??
            AlertService.updateOngoingNotification,
        _onCancelOngoingNotification = onCancelOngoingNotification ??
            AlertService.cancelOngoingNotification,
        _now = clock ?? DateTime.now,
        _alarmAutoStopDuration = alarmAutoStopDuration,
        _recordRepository = recordRepository ?? SqliteTimerRecordRepository(),
        _prefsRepo = preferencesRepository ?? PreferencesRepository(),
        _alertGateway = alertGateway ?? const NativeAlertGateway() {
    _unmodifiableAllAvailableTags = List.unmodifiable(_presetTags);
  }

  static const _prefIsCountdown = 'timer_is_countdown';
  static const _prefCountdownSeconds = 'timer_countdown_seconds';
  static const _prefKeepScreenOn = 'timer_keep_screen_on';
  static const _prefCustomTags = 'timer_custom_tags';
  static const _prefPomodoroEnabled = 'timer_pomodoro_enabled';
  static const _prefBreakDurationMinutes = 'timer_pomodoro_break_minutes';
  static const _prefAutoStartNextPhase = 'timer_pomodoro_auto_start';
  static const _prefNotificationEnabled = 'timer_notification_enabled';
  static const _prefXiaomiIslandEnabled = 'timer_xiaomi_island_enabled';
  static const _prefAlarmSoundUri = 'timer_alarm_sound_uri';
  static const _prefAlarmSoundName = 'timer_alarm_sound_name';
  static const _defaultAlarmSoundName = '系统默认闹钟';

  static const _prefSessionActive = 'timer_session_active';
  static const _prefSessionStartMs = 'timer_session_start_ms';
  static const _prefSessionResumeMs = 'timer_session_resume_ms';
  static const _prefSessionAccumulatedMs = 'timer_session_accumulated_ms';
  static const _prefSessionIsRunning = 'timer_session_is_running';
  static const _prefSessionIsCountdown = 'timer_session_is_countdown';
  static const _prefSessionCountdownMs = 'timer_session_countdown_ms';
  static const _prefSessionTags = 'timer_session_tags';
  static const _prefSessionPomodoroPhase = 'timer_session_pomodoro_phase';
  static const _prefSessionPomodoroCycles = 'timer_session_pomodoro_cycles';
  static const _prefSessionFocusDurationMs = 'timer_session_focus_duration_ms';

  final Future<void> Function()? _customPlayCountdownAlert;
  final Future<void> Function() _stopCountdownAlert;
  VoidCallback? _onRecordSaved;
  void Function(TimerRecord record)? _onRecordInserted;
  final Future<void> Function(bool enabled) _onKeepScreenOnChanged;
  final Future<void> Function(DateTime triggerAt)? _customScheduleNotification;
  final Future<void> Function() _onCancelNotification;
  final Future<void> Function(OngoingTimerNotificationState state)
      _onUpdateOngoingNotification;
  final Future<void> Function() _onCancelOngoingNotification;
  final DateTime Function() _now;
  final Duration _alarmAutoStopDuration;
  final TimerRecordRepository _recordRepository;
  final PreferencesRepository _prefsRepo;
  final NativeAlertGateway _alertGateway;

  bool _disposed = false;
  Timer? _timer;
  Timer? _alarmAutoStopTimer;
  Timer? _alarmTickTimer;
  DateTime? _startTime;
  DateTime? _resumeTime;
  int _accumulatedMilliseconds = 0;
  int _elapsedMilliseconds = 0;
  int _countdownDurationMilliseconds = 25 * 60 * 1000;
  int _focusDurationMilliseconds = 25 * 60 * 1000;
  bool _isRunning = false;
  bool _isCountdown = false;
  bool _isSaving = false;
  bool _isCompletingCountdown = false;
  bool _keepScreenOn = false;
  bool _wasRestoredFromSession = false;
  bool _pomodoroEnabled = false;
  int _breakDurationSeconds = 5 * 60;
  bool _autoStartNextPhase = true;
  PomodoroPhase _pomodoroPhase = PomodoroPhase.focus;
  int _completedPomodoroCycles = 0;

  bool _notificationEnabled = true;
  bool _xiaomiIslandEnabled = true;
  String? _alarmSoundUri;
  String _alarmSoundName = _defaultAlarmSoundName;
  bool _isAlarmRinging = false;
  int _alarmRemainingSeconds = 0;

  int _lastNotifiedSecond = -1;
  final ValueNotifier<double> _smoothProgress = ValueNotifier<double>(0.0);

  List<String> _tags = [];
  List<String> _customTags = [];
  List<String> _unmodifiableTags = const [];
  List<String> _unmodifiableCustomTags = const [];
  late List<String> _unmodifiableAllAvailableTags;

  String? _errorMessage;

  final StreamController<bool> _countdownCompleted =
      StreamController<bool>.broadcast();
  final StreamController<String> _phaseNotifications =
      StreamController<String>.broadcast();

  /// 预制标签列表
  final List<String> _presetTags = AppConstants.presetTags;

  // Getters
  bool get isRunning => _isRunning;
  bool get isCountdown => _isCountdown;
  bool get keepScreenOn => _keepScreenOn;
  bool get pomodoroEnabled => _pomodoroEnabled;
  int get breakDurationMinutes => _breakDurationSeconds ~/ 60;
  int get breakDurationSeconds => _breakDurationSeconds;
  bool get autoStartNextPhase => _autoStartNextPhase;
  PomodoroPhase get pomodoroPhase => _pomodoroPhase;
  bool get isBreakPhase => _pomodoroPhase == PomodoroPhase.shortBreak;
  int get completedPomodoroCycles => _completedPomodoroCycles;
  bool get notificationEnabled => _notificationEnabled;
  bool get xiaomiIslandEnabled => _xiaomiIslandEnabled;
  String? get alarmSoundUri => _alarmSoundUri;
  String get alarmSoundName => _alarmSoundName;
  bool get isAlarmRinging => _isAlarmRinging;
  int get alarmRemainingSeconds => _alarmRemainingSeconds;
  Stream<bool> get countdownCompleted => _countdownCompleted.stream;
  Stream<String> get phaseNotifications => _phaseNotifications.stream;
  int get countdownDurationSeconds => _countdownDurationMilliseconds ~/ 1000;
  Duration get countdownDuration =>
      Duration(milliseconds: _countdownDurationMilliseconds);
  int get elapsedSeconds => _elapsedMilliseconds ~/ 1000;
  int get currentElapsedMilliseconds => _computeLiveElapsedMilliseconds();
  List<String> get tags => _unmodifiableTags;
  List<String> get presetTags => _presetTags;
  List<String> get customTags => _unmodifiableCustomTags;
  List<String> get allAvailableTags => _unmodifiableAllAvailableTags;
  DateTime? get startTime => _startTime;
  String? get errorMessage => _errorMessage;

  /// 按可见秒阶跃的独立进度通道（仅重绘表盘 Painter，不触发 Widget 树 rebuild）。
  ValueListenable<double> get smoothProgressListenable => _smoothProgress;

  double get countdownProgress {
    if (!_isCountdown || _countdownDurationMilliseconds <= 0) return 0.0;
    return (_elapsedMilliseconds / _countdownDurationMilliseconds)
        .clamp(0.0, 1.0);
  }

  /// 计算实时表盘弧线进度（倒计时为 0..1，正计时为 60 秒循环扫秒 0..1）。
  double computeDialProgress() =>
      _dialProgressFor(_computeLiveElapsedMilliseconds());

  double _dialProgressFor(int elapsedMs) {
    if (_isCountdown) {
      if (_countdownDurationMilliseconds <= 0) return 0.0;
      return (elapsedMs / _countdownDurationMilliseconds).clamp(0.0, 1.0);
    }
    return (elapsedMs % 60000) / 60000.0;
  }

  int _steppedElapsedMilliseconds() {
    if (_isCountdown) {
      final remaining = (_countdownDurationMilliseconds - _elapsedMilliseconds)
          .clamp(0, _countdownDurationMilliseconds)
          .toInt();
      return _countdownDurationMilliseconds - (remaining ~/ 1000) * 1000;
    }
    return (_elapsedMilliseconds ~/ 1000) * 1000;
  }

  int _computeLiveElapsedMilliseconds() {
    if (!_isRunning || _resumeTime == null) {
      return _elapsedMilliseconds;
    }
    final diff = _now().difference(_resumeTime!).inMilliseconds;
    final live = _accumulatedMilliseconds + (diff > 0 ? diff : 0);
    if (_isCountdown) {
      return live.clamp(0, _countdownDurationMilliseconds).toInt();
    }
    return live;
  }

  void _updateSmoothProgress() {
    if (_disposed) return;
    final next = _dialProgressFor(_steppedElapsedMilliseconds());
    if (_smoothProgress.value != next) {
      _smoothProgress.value = next;
    }
  }

  bool consumeRestoredFlag() {
    final restored = _wasRestoredFromSession;
    _wasRestoredFromSession = false;
    return restored;
  }

  String get formattedTime {
    final milliseconds = _isCountdown
        ? (_countdownDurationMilliseconds - _elapsedMilliseconds)
            .clamp(0, _countdownDurationMilliseconds)
        : _elapsedMilliseconds;
    return TimeFormatter.formatTimerDisplay(milliseconds.toInt());
  }

  int _currentDisplayedSecond() {
    if (_isCountdown) {
      return (_countdownDurationMilliseconds - _elapsedMilliseconds)
              .clamp(0, _countdownDurationMilliseconds) ~/
          1000;
    }
    return _elapsedMilliseconds ~/ 1000;
  }

  void _syncThrottleSnapshot() {
    _lastNotifiedSecond = _currentDisplayedSecond();
    _updateSmoothProgress();
  }

  void _resetThrottleSnapshot() {
    _lastNotifiedSecond = -1;
    _updateSmoothProgress();
  }

  /// 仅当可见秒数变化时触发 Widget 树 notifyListeners()（统一 1Hz 节流），
  /// 表盘连续弧度通过 smoothProgressListenable 单独驱动。
  void _notifyIfTickVisibleChanged() {
    _updateSmoothProgress();
    final displayedSecond = _currentDisplayedSecond();
    if (displayedSecond != _lastNotifiedSecond) {
      _lastNotifiedSecond = displayedSecond;
      _safeNotify();
    }
  }

  void _setTagsInternal(List<String> next) {
    _tags = next;
    _unmodifiableTags =
        next.isEmpty ? const [] : List<String>.unmodifiable(next);
  }

  void _setCustomTagsInternal(List<String> next) {
    _customTags = next;
    _unmodifiableCustomTags =
        next.isEmpty ? const [] : List<String>.unmodifiable(next);
    _unmodifiableAllAvailableTags =
        List<String>.unmodifiable([..._presetTags, ...next]);
  }

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  void _enqueuePrefWrite(Future<void> Function(SharedPreferences prefs) task) {
    unawaited(_prefsRepo.enqueueWrite(task, debugContext: '写入计时偏好'));
  }

  /// 设置标签
  void setTags(List<String> tags) {
    _setTagsInternal(List.from(tags));
    _errorMessage = null;
    if (_startTime != null) {
      _persistSession();
      _syncOngoingNotification();
    }
    _safeNotify();
  }

  /// 添加自定义标签并持久化
  void addCustomTag(String rawTag) {
    final tag = rawTag.trim();
    if (tag.isEmpty) return;

    if (!_presetTags.contains(tag) && !_customTags.contains(tag)) {
      _setCustomTagsInternal([..._customTags, tag]);
      final snapshot = _unmodifiableCustomTags;
      _enqueuePrefWrite(
        (prefs) => prefs.setStringList(_prefCustomTags, snapshot),
      );
    }

    if (!_tags.contains(tag)) {
      _setTagsInternal([..._tags, tag]);
    }
    _errorMessage = null;
    if (_startTime != null) {
      _persistSession();
      _syncOngoingNotification();
    }
    _safeNotify();
  }

  /// 移除持久化的自定义标签
  void removeCustomTag(String tag) {
    if (!_customTags.contains(tag)) return;
    _setCustomTagsInternal(_customTags.where((item) => item != tag).toList());
    final snapshot = _unmodifiableCustomTags;
    _enqueuePrefWrite(
      (prefs) => prefs.setStringList(_prefCustomTags, snapshot),
    );
    _safeNotify();
  }

  /// 设置屏幕常亮
  void setKeepScreenOn(bool enabled) {
    if (_keepScreenOn == enabled) return;
    _keepScreenOn = enabled;
    _safeNotify();
    _enqueuePrefWrite((prefs) => prefs.setBool(_prefKeepScreenOn, enabled));
    unawaited(_onKeepScreenOnChanged(enabled));
  }

  /// 开启或关闭番茄钟自动循环。
  void setPomodoroEnabled(bool enabled) {
    if (_isRunning || _startTime != null) return;
    _pomodoroEnabled = enabled;
    if (enabled && !_isCountdown) {
      _isCountdown = true;
      _elapsedMilliseconds = 0;
    }
    _errorMessage = null;
    _updateSmoothProgress();
    _safeNotify();
    _enqueuePrefWrite((prefs) async {
      await prefs.setBool(_prefPomodoroEnabled, enabled);
      await prefs.setBool(_prefIsCountdown, _isCountdown);
    });
  }

  /// 设置番茄钟短休息时长（分钟）。
  void setBreakDurationMinutes(int minutes) {
    if (_isRunning || _startTime != null || minutes <= 0) return;
    _breakDurationSeconds = minutes * 60;
    _errorMessage = null;
    _safeNotify();
    _enqueuePrefWrite(
      (prefs) => prefs.setInt(_prefBreakDurationMinutes, minutes),
    );
  }

  @visibleForTesting
  void setBreakDurationSeconds(int seconds) {
    if (_isRunning || _startTime != null || seconds <= 0) return;
    _breakDurationSeconds = seconds;
    _errorMessage = null;
    _safeNotify();
  }

  /// 设置是否自动衔接下一轮（专注 ↔ 休息）。
  void setAutoStartNextPhase(bool enabled) {
    _autoStartNextPhase = enabled;
    _safeNotify();
    _enqueuePrefWrite(
      (prefs) => prefs.setBool(_prefAutoStartNextPhase, enabled),
    );
  }

  /// 倒计时进行中或暂停时临时追加分钟数（如 +1分 / +5分）。
  void addCountdownMinutes(int minutes) {
    if (!_isCountdown || minutes <= 0 || _isCompletingCountdown || _isSaving) {
      return;
    }
    final addMs = minutes * 60 * 1000;
    _countdownDurationMilliseconds += addMs;
    if (_pomodoroPhase == PomodoroPhase.focus && _startTime == null) {
      _focusDurationMilliseconds = _countdownDurationMilliseconds;
    }
    _syncThrottleSnapshot();
    if (_startTime != null) {
      _persistSession();
      _syncOngoingNotification();
      if (_isRunning) {
        _scheduleCountdownReminderIfNeeded();
      }
    } else {
      _saveModeAndDurationPreferences();
    }
    _safeNotify();
  }

  /// 开启或关闭系统通知栏接入。
  void setNotificationEnabled(bool enabled) {
    if (_notificationEnabled == enabled) return;
    _notificationEnabled = enabled;
    _safeNotify();
    _enqueuePrefWrite(
      (prefs) => prefs.setBool(_prefNotificationEnabled, enabled),
    );
    if (enabled) {
      _syncOngoingNotification();
      if (_isRunning) {
        _scheduleCountdownReminderIfNeeded();
      }
    } else {
      unawaited(_onCancelOngoingNotification());
      unawaited(_onCancelNotification());
    }
  }

  /// 开启或关闭小米澎湃 OS 灵动岛/超级岛适配。
  void setXiaomiIslandEnabled(bool enabled) {
    if (_xiaomiIslandEnabled == enabled) return;
    _xiaomiIslandEnabled = enabled;
    _safeNotify();
    _enqueuePrefWrite(
      (prefs) => prefs.setBool(_prefXiaomiIslandEnabled, enabled),
    );
    if (_notificationEnabled && _startTime != null) {
      _syncOngoingNotification();
    }
    if (_notificationEnabled && _isRunning && _isCountdown) {
      _scheduleCountdownReminderIfNeeded();
    }
  }

  /// 设置结束闹钟音频。
  void setAlarmSound({
    required String? uri,
    required String name,
  }) {
    final trimmedName = name.trim();
    final effectiveName =
        trimmedName.isEmpty ? _defaultAlarmSoundName : trimmedName;
    _alarmSoundUri = uri;
    _alarmSoundName = effectiveName;
    _safeNotify();
    _enqueuePrefWrite((prefs) async {
      if (uri != null && uri.isNotEmpty) {
        await prefs.setString(_prefAlarmSoundUri, uri);
      } else {
        await prefs.remove(_prefAlarmSoundUri);
      }
      await prefs.setString(_prefAlarmSoundName, effectiveName);
    });
    if (_notificationEnabled && _isRunning && _isCountdown) {
      _scheduleCountdownReminderIfNeeded();
    }
  }

  /// 恢复系统默认闹钟铃声。
  void resetAlarmSound() {
    setAlarmSound(uri: null, name: _defaultAlarmSoundName);
  }

  /// 试听当前所选闹钟铃声（响铃中再次调用可停止，默认 10 秒自动停止）。
  Future<void> previewAlarmSound() async {
    if (_isAlarmRinging) {
      await stopAlarm();
      return;
    }
    _startAlarmRinging(
      title: '闹钟试听',
      body: _alarmSoundName,
      showNotification: false,
    );
  }

  /// 立即停止当前响铃的闹钟。
  Future<void> stopAlarm() async {
    _cancelAlarmTimers();
    final changed = _isAlarmRinging || _alarmRemainingSeconds != 0;
    _isAlarmRinging = false;
    _alarmRemainingSeconds = 0;
    if (changed) {
      _safeNotify();
    }
    await _stopCountdownAlert();
  }

  /// 响应原生层回传的响铃状态变化。
  void handleNativeAlarmStateChanged(bool isRinging, int remainingSeconds) {
    if (_disposed) return;
    if (!isRinging) {
      _cancelAlarmTimers();
      if (_isAlarmRinging || _alarmRemainingSeconds != 0) {
        _isAlarmRinging = false;
        _alarmRemainingSeconds = 0;
        _safeNotify();
      }
      return;
    }

    final safeRemaining = remainingSeconds > 0
        ? remainingSeconds
        : _alarmAutoStopDuration.inSeconds;
    final wasRinging = _isAlarmRinging;
    _isAlarmRinging = true;
    _alarmRemainingSeconds = safeRemaining;
    if (!wasRinging) {
      _restartAlarmCountdownTimers(Duration(seconds: safeRemaining));
    }
    _safeNotify();
  }

  /// 从原生层同步当前闹钟是否仍在响铃。
  Future<void> syncAlarmStateFromNative() async {
    if (_disposed || _customPlayCountdownAlert != null) return;
    final wasRingingBeforeQuery = _isAlarmRinging;
    final state = await _alertGateway.getAlarmState();
    if (_disposed) return;
    if (state.isRinging) {
      handleNativeAlarmStateChanged(true, state.remainingSeconds);
    } else if (wasRingingBeforeQuery && _isAlarmRinging) {
      _cancelAlarmTimers();
      _isAlarmRinging = false;
      _alarmRemainingSeconds = 0;
      _safeNotify();
    }
  }

  /// 处理通知栏快捷操作。
  void handleNativeNotificationAction(String action) {
    if (_disposed) return;
    switch (action) {
      case 'pause':
        pauseTimer();
        break;
      case 'resume':
        resumeTimer();
        break;
      case 'stop':
        unawaited(stopTimer());
        break;
      case 'skip_break':
        skipBreak();
        break;
      case 'stop_alarm':
        unawaited(stopAlarm());
        break;
    }
  }

  void _cancelAlarmTimers() {
    _alarmAutoStopTimer?.cancel();
    _alarmAutoStopTimer = null;
    _alarmTickTimer?.cancel();
    _alarmTickTimer = null;
  }

  void _restartAlarmCountdownTimers(Duration duration) {
    _cancelAlarmTimers();
    if (duration <= Duration.zero) {
      unawaited(stopAlarm());
      return;
    }

    _alarmAutoStopTimer = Timer(duration, () {
      if (!_disposed) {
        unawaited(stopAlarm());
      }
    });

    if (duration.inSeconds > 1) {
      _alarmTickTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (_disposed || !_isAlarmRinging) {
          timer.cancel();
          return;
        }
        if (_alarmRemainingSeconds > 1) {
          _alarmRemainingSeconds--;
          _safeNotify();
        } else {
          timer.cancel();
        }
      });
    }
  }

  void _startAlarmRinging({
    required String title,
    required String body,
    bool showNotification = false,
  }) {
    if (_disposed) return;
    final duration = _alarmAutoStopDuration;
    final initialSeconds = duration.inSeconds > 0
        ? duration.inSeconds
        : (duration.inMilliseconds > 0 ? 1 : 0);

    _isAlarmRinging = true;
    _alarmRemainingSeconds = initialSeconds;
    _restartAlarmCountdownTimers(duration);
    _safeNotify();

    final customAlert = _customPlayCountdownAlert;
    if (customAlert != null) {
      unawaited(customAlert());
    } else {
      unawaited(
        _alertGateway.playCountdownAlarm(
          soundUri: _alarmSoundUri,
          durationSeconds: initialSeconds,
          title: title,
          body: body,
          showNotification: showNotification && _notificationEnabled,
          xiaomiIslandEnabled: _xiaomiIslandEnabled,
        ),
      );
    }
  }

  /// 绑定记录保存成功回调（兼容旧版全量通知）。
  void setOnRecordSaved(VoidCallback? callback) {
    _onRecordSaved = callback;
  }

  /// 绑定记录增量插入回调（供 RecordsProvider 走 O(1) 缓存同步）。
  void setOnRecordInserted(void Function(TimerRecord record)? callback) {
    _onRecordInserted = callback;
  }

  /// 从本地偏好设置恢复模式、倒计时时长、番茄循环、常亮设置、自定义标签及未完成会话。
  Future<void> loadPreferences() async {
    try {
      await _prefsRepo.flush();
      final prefs = await SharedPreferences.getInstance();
      if (_disposed) return;

      final savedCustomTags = prefs.getStringList(_prefCustomTags);
      final savedKeepScreenOn = prefs.getBool(_prefKeepScreenOn);
      final savedPomodoro = prefs.getBool(_prefPomodoroEnabled);
      final savedBreakMinutes = prefs.getInt(_prefBreakDurationMinutes);
      final savedAutoStart = prefs.getBool(_prefAutoStartNextPhase);
      final savedNotificationEnabled = prefs.getBool(_prefNotificationEnabled);
      final savedXiaomiIslandEnabled = prefs.getBool(_prefXiaomiIslandEnabled);
      final savedAlarmSoundUri = prefs.getString(_prefAlarmSoundUri);
      final savedAlarmSoundName = prefs.getString(_prefAlarmSoundName);
      var changed = false;

      if (savedCustomTags != null) {
        _setCustomTagsInternal(List<String>.from(savedCustomTags));
        changed = true;
      }

      if (savedKeepScreenOn != null && savedKeepScreenOn != _keepScreenOn) {
        _keepScreenOn = savedKeepScreenOn;
        changed = true;
        unawaited(_onKeepScreenOnChanged(_keepScreenOn));
      }

      if (savedPomodoro != null && savedPomodoro != _pomodoroEnabled) {
        _pomodoroEnabled = savedPomodoro;
        changed = true;
      }

      if (savedBreakMinutes != null &&
          savedBreakMinutes > 0 &&
          savedBreakMinutes * 60 != _breakDurationSeconds) {
        _breakDurationSeconds = savedBreakMinutes * 60;
        changed = true;
      }

      if (savedAutoStart != null && savedAutoStart != _autoStartNextPhase) {
        _autoStartNextPhase = savedAutoStart;
        changed = true;
      }

      if (savedNotificationEnabled != null &&
          savedNotificationEnabled != _notificationEnabled) {
        _notificationEnabled = savedNotificationEnabled;
        changed = true;
      }

      if (savedXiaomiIslandEnabled != null &&
          savedXiaomiIslandEnabled != _xiaomiIslandEnabled) {
        _xiaomiIslandEnabled = savedXiaomiIslandEnabled;
        changed = true;
      }

      if (savedAlarmSoundUri != _alarmSoundUri) {
        _alarmSoundUri = savedAlarmSoundUri;
        changed = true;
      }

      if (savedAlarmSoundName != null &&
          savedAlarmSoundName.isNotEmpty &&
          savedAlarmSoundName != _alarmSoundName) {
        _alarmSoundName = savedAlarmSoundName;
        changed = true;
      }

      if (_isRunning || _startTime != null) {
        if (changed) _safeNotify();
        return;
      }

      final savedMode = prefs.getBool(_prefIsCountdown);
      final savedSeconds = prefs.getInt(_prefCountdownSeconds);
      if (savedMode != null && savedMode != _isCountdown) {
        _isCountdown = savedMode;
        changed = true;
      }
      if (savedSeconds != null &&
          savedSeconds > 0 &&
          savedSeconds * 1000 != _countdownDurationMilliseconds) {
        _countdownDurationMilliseconds = savedSeconds * 1000;
        _focusDurationMilliseconds = _countdownDurationMilliseconds;
        changed = true;
      }

      if (prefs.getBool(_prefSessionActive) == true) {
        final startMs = prefs.getInt(_prefSessionStartMs);
        if (startMs != null) {
          _startTime = DateTime.fromMillisecondsSinceEpoch(startMs);
          _accumulatedMilliseconds =
              prefs.getInt(_prefSessionAccumulatedMs) ?? 0;
          _isCountdown = prefs.getBool(_prefSessionIsCountdown) ?? _isCountdown;
          _countdownDurationMilliseconds =
              prefs.getInt(_prefSessionCountdownMs) ??
                  _countdownDurationMilliseconds;
          _focusDurationMilliseconds =
              prefs.getInt(_prefSessionFocusDurationMs) ??
                  _focusDurationMilliseconds;
          final savedPhase = prefs.getString(_prefSessionPomodoroPhase);
          _pomodoroPhase = savedPhase == PomodoroPhase.shortBreak.name
              ? PomodoroPhase.shortBreak
              : PomodoroPhase.focus;
          _completedPomodoroCycles =
              prefs.getInt(_prefSessionPomodoroCycles) ?? 0;
          _setTagsInternal(
            List<String>.from(
              prefs.getStringList(_prefSessionTags) ?? const <String>[],
            ),
          );
          _isRunning = prefs.getBool(_prefSessionIsRunning) ?? false;
          final resumeMs = prefs.getInt(_prefSessionResumeMs);
          _resumeTime = resumeMs != null
              ? DateTime.fromMillisecondsSinceEpoch(resumeMs)
              : null;
          _wasRestoredFromSession = true;
          changed = true;

          if (_isRunning && _resumeTime != null) {
            final diff = _now().difference(_resumeTime!).inMilliseconds;
            _elapsedMilliseconds =
                _accumulatedMilliseconds + (diff > 0 ? diff : 0);
            if (_isCountdown &&
                _elapsedMilliseconds >= _countdownDurationMilliseconds) {
              _elapsedMilliseconds = _countdownDurationMilliseconds;
              _syncThrottleSnapshot();
              _safeNotify();
              unawaited(_completeCountdown());
              return;
            }
            _syncThrottleSnapshot();
            _startPeriodicTimer();
            _syncOngoingNotification();
            _scheduleCountdownReminderIfNeeded();
          } else {
            _isRunning = false;
            _resumeTime = null;
            _elapsedMilliseconds = _accumulatedMilliseconds;
            _syncThrottleSnapshot();
            _syncOngoingNotification();
          }
        }
      }

      _updateSmoothProgress();
      if (changed) _safeNotify();
    } catch (e) {
      debugPrint('加载偏好设置失败: $e');
    }
  }

  void _saveModeAndDurationPreferences() {
    final isCountdown = _isCountdown;
    final seconds = _focusDurationMilliseconds ~/ 1000;
    final pomodoroEnabled = _pomodoroEnabled;
    _enqueuePrefWrite((prefs) async {
      await prefs.setBool(_prefIsCountdown, isCountdown);
      await prefs.setInt(_prefCountdownSeconds, seconds);
      await prefs.setBool(_prefPomodoroEnabled, pomodoroEnabled);
    });
  }

  void _persistSession() {
    if (_startTime == null) return;
    final startMs = _startTime!.millisecondsSinceEpoch;
    final resumeMs = _resumeTime?.millisecondsSinceEpoch;
    final accumulatedMs = _accumulatedMilliseconds;
    final isRunning = _isRunning;
    final isCountdown = _isCountdown;
    final countdownMs = _countdownDurationMilliseconds;
    final focusMs = _focusDurationMilliseconds;
    final phaseName = _pomodoroPhase.name;
    final cycles = _completedPomodoroCycles;
    final tagsSnapshot = List<String>.from(_tags);

    _enqueuePrefWrite((prefs) async {
      await prefs.setBool(_prefSessionActive, true);
      await prefs.setInt(_prefSessionStartMs, startMs);
      if (resumeMs != null) {
        await prefs.setInt(_prefSessionResumeMs, resumeMs);
      } else {
        await prefs.remove(_prefSessionResumeMs);
      }
      await prefs.setInt(_prefSessionAccumulatedMs, accumulatedMs);
      await prefs.setBool(_prefSessionIsRunning, isRunning);
      await prefs.setBool(_prefSessionIsCountdown, isCountdown);
      await prefs.setInt(_prefSessionCountdownMs, countdownMs);
      await prefs.setInt(_prefSessionFocusDurationMs, focusMs);
      await prefs.setString(_prefSessionPomodoroPhase, phaseName);
      await prefs.setInt(_prefSessionPomodoroCycles, cycles);
      await prefs.setStringList(_prefSessionTags, tagsSnapshot);
    });
  }

  void _clearSession() {
    _enqueuePrefWrite((prefs) async {
      await prefs.remove(_prefSessionActive);
      await prefs.remove(_prefSessionStartMs);
      await prefs.remove(_prefSessionResumeMs);
      await prefs.remove(_prefSessionAccumulatedMs);
      await prefs.remove(_prefSessionIsRunning);
      await prefs.remove(_prefSessionIsCountdown);
      await prefs.remove(_prefSessionCountdownMs);
      await prefs.remove(_prefSessionFocusDurationMs);
      await prefs.remove(_prefSessionPomodoroPhase);
      await prefs.remove(_prefSessionPomodoroCycles);
      await prefs.remove(_prefSessionTags);
    });
  }

  void _syncOngoingNotification() {
    if (_disposed) return;
    if (!_notificationEnabled || _startTime == null) {
      unawaited(_onCancelOngoingNotification());
      return;
    }

    final nowMs = _now().millisecondsSinceEpoch;
    final int baseTimeMillis;
    if (_isRunning) {
      if (_isCountdown) {
        final remainingMs =
            (_countdownDurationMilliseconds - _elapsedMilliseconds)
                .clamp(0, _countdownDurationMilliseconds);
        baseTimeMillis = nowMs + remainingMs;
      } else {
        baseTimeMillis = nowMs - _elapsedMilliseconds;
      }
    } else {
      baseTimeMillis = nowMs;
    }

    final title = PomodoroStateMachine.notificationTitle(
      isBreakPhase: isBreakPhase,
      isRunning: _isRunning,
      isCountdown: _isCountdown,
      pomodoroEnabled: _pomodoroEnabled,
      completedCycles: _completedPomodoroCycles,
    );
    final subtitle = PomodoroStateMachine.notificationSubtitle(
      tags: _tags,
      isRunning: _isRunning,
      isBreakPhase: isBreakPhase,
    );

    unawaited(
      _onUpdateOngoingNotification(
        OngoingTimerNotificationState(
          title: title,
          subtitle: subtitle,
          isRunning: _isRunning,
          isCountdown: _isCountdown,
          isBreakPhase: isBreakPhase,
          baseTimeMillis: baseTimeMillis,
          totalDurationMillis:
              _isCountdown ? _countdownDurationMilliseconds : 0,
          pausedDisplayText: formattedTime,
          xiaomiIslandEnabled: _xiaomiIslandEnabled,
        ),
      ),
    );
  }

  void _scheduleCountdownReminderIfNeeded() {
    if (!_notificationEnabled || !_isCountdown) return;
    final remainingMs = (_countdownDurationMilliseconds - _elapsedMilliseconds)
        .clamp(0, _countdownDurationMilliseconds);
    if (remainingMs <= 0) return;
    final triggerAt = _now().add(Duration(milliseconds: remainingMs));
    final customScheduler = _customScheduleNotification;
    if (customScheduler != null) {
      unawaited(customScheduler(triggerAt));
      return;
    }
    if (isBreakPhase) {
      unawaited(
        _alertGateway.scheduleCountdownNotification(
          triggerAt,
          title: '休息结束',
          body: '准备开始下一轮专注',
          soundUri: _alarmSoundUri,
          xiaomiIslandEnabled: _xiaomiIslandEnabled,
          notificationEnabled: _notificationEnabled,
          alarmDurationSeconds: _alarmAutoStopDuration.inSeconds,
        ),
      );
    } else {
      unawaited(
        _alertGateway.scheduleCountdownNotification(
          triggerAt,
          soundUri: _alarmSoundUri,
          xiaomiIslandEnabled: _xiaomiIslandEnabled,
          notificationEnabled: _notificationEnabled,
          alarmDurationSeconds: _alarmAutoStopDuration.inSeconds,
        ),
      );
    }
  }

  /// 切换正计时和倒计时模式。
  void setCountdownMode(bool enabled) {
    if (_isRunning || _startTime != null) return;
    _isCountdown = enabled;
    if (!enabled) {
      _pomodoroEnabled = false;
    }
    _elapsedMilliseconds = 0;
    _errorMessage = null;
    _resetThrottleSnapshot();
    _safeNotify();
    _saveModeAndDurationPreferences();
  }

  /// 设置倒计时目标时长。
  void setCountdownDuration(int seconds) {
    if (_isRunning || _startTime != null || seconds <= 0) return;
    _countdownDurationMilliseconds = seconds * 1000;
    if (_pomodoroPhase == PomodoroPhase.focus) {
      _focusDurationMilliseconds = _countdownDurationMilliseconds;
    }
    _errorMessage = null;
    _resetThrottleSnapshot();
    _safeNotify();
    _saveModeAndDurationPreferences();
  }

  /// 设置倒计时的时、分、秒。
  void setCountdownDurationParts({
    required int hours,
    required int minutes,
    required int seconds,
  }) {
    final totalSeconds = hours * 3600 + minutes * 60 + seconds;
    setCountdownDuration(totalSeconds);
  }

  /// 启动计时器
  void startTimer() {
    if (_isRunning) return;

    _startTime = _now();
    _resumeTime = _startTime;
    _accumulatedMilliseconds = 0;
    _elapsedMilliseconds = 0;
    _isRunning = true;
    _errorMessage = null;

    _syncThrottleSnapshot();
    _startPeriodicTimer();
    _persistSession();
    _syncOngoingNotification();
    _scheduleCountdownReminderIfNeeded();
    _safeNotify();
  }

  /// 暂停计时器
  void pauseTimer() {
    if (!_isRunning) return;

    _timer?.cancel();
    _isRunning = false;

    if (_resumeTime != null) {
      _accumulatedMilliseconds +=
          _now().difference(_resumeTime!).inMilliseconds;
    }
    _resumeTime = null;
    _elapsedMilliseconds = _accumulatedMilliseconds;

    _resetThrottleSnapshot();
    _persistSession();
    _syncOngoingNotification();
    unawaited(_onCancelNotification());
    _safeNotify();
  }

  /// 继续计时器
  void resumeTimer() {
    if (_isRunning || _startTime == null) return;

    _isRunning = true;
    _resumeTime = _now();

    _syncThrottleSnapshot();
    _startPeriodicTimer();
    _persistSession();
    _syncOngoingNotification();
    _scheduleCountdownReminderIfNeeded();
    _safeNotify();
  }

  /// 跳过当前短休息阶段并切回专注阶段。
  void skipBreak() {
    if (_pomodoroPhase != PomodoroPhase.shortBreak ||
        _isSaving ||
        _isCompletingCountdown) {
      return;
    }
    _timer?.cancel();
    unawaited(_onCancelNotification());

    _pomodoroPhase = PomodoroPhase.focus;
    _countdownDurationMilliseconds = _focusDurationMilliseconds;
    _startTime = null;
    _resumeTime = null;
    _accumulatedMilliseconds = 0;
    _elapsedMilliseconds = 0;
    _isRunning = false;
    _errorMessage = null;
    _resetThrottleSnapshot();

    if (_autoStartNextPhase) {
      startTimer();
    } else {
      _clearSession();
      _syncOngoingNotification();
      _safeNotify();
    }
  }

  void _startPeriodicTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(
      const Duration(milliseconds: AppConstants.timerUpdateIntervalMs),
      (timer) {
        if (_disposed || _isCompletingCountdown || _isSaving) return;
        if (_resumeTime != null) {
          _elapsedMilliseconds = _accumulatedMilliseconds +
              _now().difference(_resumeTime!).inMilliseconds;
          if (_isCountdown &&
              _elapsedMilliseconds >= _countdownDurationMilliseconds) {
            _elapsedMilliseconds = _countdownDurationMilliseconds;
            _updateSmoothProgress();
            unawaited(_completeCountdown());
            return;
          }
          _notifyIfTickVisibleChanged();
        }
      },
    );
  }

  Future<void> _completeCountdown() async {
    if (_disposed ||
        _isCompletingCountdown ||
        _isSaving ||
        _startTime == null) {
      return;
    }
    _isCompletingCountdown = true;
    _timer?.cancel();
    _isRunning = false;
    _resumeTime = null;
    _accumulatedMilliseconds = _countdownDurationMilliseconds;
    _elapsedMilliseconds = _countdownDurationMilliseconds;
    _resetThrottleSnapshot();

    try {
      unawaited(_onCancelNotification());
      unawaited(_onCancelOngoingNotification());

      if (_pomodoroPhase == PomodoroPhase.shortBreak) {
        _startAlarmRinging(
          title: '休息结束',
          body: '准备开始下一轮专注',
          showNotification: true,
        );
        _pomodoroPhase = PomodoroPhase.focus;
        _countdownDurationMilliseconds = _focusDurationMilliseconds;
        _startTime = null;
        _resumeTime = null;
        _accumulatedMilliseconds = 0;
        _elapsedMilliseconds = 0;
        _isRunning = false;
        _errorMessage = null;

        if (!_phaseNotifications.isClosed) {
          _phaseNotifications.add(
            '休息结束，开始第 ${_completedPomodoroCycles + 1} 轮专注',
          );
        }

        if (_autoStartNextPhase && !_disposed) {
          startTimer();
        } else {
          _clearSession();
          _updateSmoothProgress();
          _safeNotify();
        }
        return;
      }

      final preservedTags = List<String>.from(_tags);
      final shouldCycle = _pomodoroEnabled;
      final saved = await stopTimer();
      _startAlarmRinging(
        title: '倒计时结束',
        body: shouldCycle
            ? '第 ${_completedPomodoroCycles + 1} 轮专注已完成'
            : '本次专注已完成',
        showNotification: true,
      );
      if (!_countdownCompleted.isClosed) {
        _countdownCompleted.add(saved);
      }

      if (saved && shouldCycle && !_disposed) {
        _completedPomodoroCycles++;
        _pomodoroPhase = PomodoroPhase.shortBreak;
        _setTagsInternal(preservedTags);
        _countdownDurationMilliseconds = _breakDurationSeconds * 1000;
        _elapsedMilliseconds = 0;

        if (!_phaseNotifications.isClosed) {
          _phaseNotifications.add(
            '第 $_completedPomodoroCycles 轮专注完成，进入 ${TimeFormatter.formatDurationCompactChinese(_breakDurationSeconds)} 休息',
          );
        }

        if (_autoStartNextPhase) {
          startTimer();
        } else {
          _clearSession();
          _updateSmoothProgress();
          _safeNotify();
        }
      }
    } finally {
      _isCompletingCountdown = false;
    }
  }

  /// 从后台切回前台时立即同步时钟并检查倒计时是否结束。
  void syncWithClock() {
    if (_disposed || _isCompletingCountdown || _isSaving) return;
    if (!_isRunning || _resumeTime == null) return;
    _elapsedMilliseconds = _accumulatedMilliseconds +
        _now().difference(_resumeTime!).inMilliseconds;
    if (_isCountdown &&
        _elapsedMilliseconds >= _countdownDurationMilliseconds) {
      _elapsedMilliseconds = _countdownDurationMilliseconds;
      _updateSmoothProgress();
      unawaited(_completeCountdown());
      return;
    }
    _notifyIfTickVisibleChanged();
  }

  /// 停止计时器并保存记录
  Future<bool> stopTimer() async {
    if (_startTime == null || _isSaving) return false;

    if (_pomodoroPhase == PomodoroPhase.shortBreak) {
      _reset();
      return false;
    }

    _isSaving = true;
    _timer?.cancel();
    if (_isRunning && _resumeTime != null) {
      _elapsedMilliseconds = _accumulatedMilliseconds +
          _now().difference(_resumeTime!).inMilliseconds;
      if (_isCountdown) {
        _elapsedMilliseconds = _elapsedMilliseconds
            .clamp(0, _countdownDurationMilliseconds)
            .toInt();
      }
    }
    _accumulatedMilliseconds = _elapsedMilliseconds;
    _resumeTime = null;
    _isRunning = false;

    if (_elapsedMilliseconds < 1000) {
      _reset();
      _isSaving = false;
      return false;
    }

    final endTime = _now();

    final record = TimerRecord(
      startTime: _startTime!,
      endTime: endTime,
      duration: _elapsedMilliseconds ~/ 1000,
      tags: _tags.isEmpty ? null : List.from(_tags),
      date: TimeFormatter.formatDate(_startTime!),
    );

    try {
      final insertedId = await _recordRepository.insertRecord(record);
      final savedRecord = TimerRecord(
        id: insertedId,
        startTime: record.startTime,
        endTime: record.endTime,
        duration: record.duration,
        tags: record.tags,
        date: record.date,
      );
      _errorMessage = null;
      _reset(preserveCycles: _pomodoroEnabled);
      if (_onRecordInserted != null) {
        _onRecordInserted!.call(savedRecord);
      } else {
        _onRecordSaved?.call();
      }
      return true;
    } catch (e, stackTrace) {
      _errorMessage = '保存记录失败: $e';
      if (kDebugMode) {
        debugPrint('保存记录失败: $e\n$stackTrace');
      }
      _safeNotify();
      return false;
    } finally {
      _isSaving = false;
    }
  }

  void _reset({bool preserveCycles = false}) {
    _timer?.cancel();
    _startTime = null;
    _resumeTime = null;
    _accumulatedMilliseconds = 0;
    _elapsedMilliseconds = 0;
    _isRunning = false;
    _pomodoroPhase = PomodoroPhase.focus;
    _countdownDurationMilliseconds = _focusDurationMilliseconds;
    if (!preserveCycles) {
      _completedPomodoroCycles = 0;
    }
    _setTagsInternal(const []);
    _errorMessage = null;
    _resetThrottleSnapshot();
    _clearSession();
    unawaited(_onCancelNotification());
    unawaited(_onCancelOngoingNotification());
    _safeNotify();
  }

  /// 重置计时器（公共接口）
  void resetTimer() {
    _reset();
  }

  /// 清除错误信息
  void clearError() {
    _errorMessage = null;
    _safeNotify();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _cancelAlarmTimers();
    _smoothProgress.dispose();
    _countdownCompleted.close();
    _phaseNotifications.close();
    super.dispose();
  }
}
