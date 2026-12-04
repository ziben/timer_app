import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/timer_record.dart';
import '../services/database_service.dart';
import '../services/alert_service.dart';
import '../constants/app_constants.dart';
import '../utils/time_formatter.dart';

/// 计时器状态管理类
///
/// 负责管理计时器的完整生命周期，包括：
/// - 启动、暂停、继续、停止计时
/// - 记录与自定义标签管理
/// - 偏好设置、常亮状态、异常中断会话恢复与后台通知预约
/// - 自动保存完成的记录到数据库
class TimerProvider extends ChangeNotifier {
  TimerProvider({
    Future<void> Function()? playCountdownAlert,
    VoidCallback? onRecordSaved,
    Future<void> Function(bool enabled)? onKeepScreenOnChanged,
    Future<void> Function(DateTime triggerAt)? onScheduleNotification,
    Future<void> Function()? onCancelNotification,
  })  : _playCountdownAlert =
            playCountdownAlert ?? AlertService.playCountdownFinished,
        _onRecordSaved = onRecordSaved,
        _onKeepScreenOnChanged =
            onKeepScreenOnChanged ?? AlertService.setKeepScreenOn,
        _onScheduleNotification =
            onScheduleNotification ?? AlertService.scheduleCountdownNotification,
        _onCancelNotification =
            onCancelNotification ?? AlertService.cancelCountdownNotification;

  static const _prefIsCountdown = 'timer_is_countdown';
  static const _prefCountdownSeconds = 'timer_countdown_seconds';
  static const _prefKeepScreenOn = 'timer_keep_screen_on';
  static const _prefCustomTags = 'timer_custom_tags';

  static const _prefSessionActive = 'timer_session_active';
  static const _prefSessionStartMs = 'timer_session_start_ms';
  static const _prefSessionResumeMs = 'timer_session_resume_ms';
  static const _prefSessionAccumulatedMs = 'timer_session_accumulated_ms';
  static const _prefSessionIsRunning = 'timer_session_is_running';
  static const _prefSessionIsCountdown = 'timer_session_is_countdown';
  static const _prefSessionCountdownMs = 'timer_session_countdown_ms';
  static const _prefSessionTags = 'timer_session_tags';

  final Future<void> Function() _playCountdownAlert;
  VoidCallback? _onRecordSaved;
  final Future<void> Function(bool enabled) _onKeepScreenOnChanged;
  final Future<void> Function(DateTime triggerAt) _onScheduleNotification;
  final Future<void> Function() _onCancelNotification;

  bool _disposed = false;
  Timer? _timer;
  DateTime? _startTime;
  DateTime? _resumeTime;
  int _accumulatedMilliseconds = 0;
  int _elapsedMilliseconds = 0;
  int _countdownDurationMilliseconds = 25 * 60 * 1000;
  bool _isRunning = false;
  bool _isCountdown = false;
  bool _isSaving = false;
  bool _isCompletingCountdown = false;
  bool _keepScreenOn = false;
  bool _wasRestoredFromSession = false;
  List<String> _tags = [];
  List<String> _customTags = [];
  String? _errorMessage;
  Future<void> _prefsQueue = Future.value();

  final StreamController<bool> _countdownCompleted =
      StreamController<bool>.broadcast();

  /// 预制标签列表
  final List<String> _presetTags = AppConstants.presetTags;

  final DatabaseService _databaseService = DatabaseService.instance;

  // Getters

  bool get isRunning => _isRunning;
  bool get isCountdown => _isCountdown;
  bool get keepScreenOn => _keepScreenOn;
  Stream<bool> get countdownCompleted => _countdownCompleted.stream;
  int get countdownDurationSeconds => _countdownDurationMilliseconds ~/ 1000;
  Duration get countdownDuration =>
      Duration(milliseconds: _countdownDurationMilliseconds);
  int get elapsedSeconds => _elapsedMilliseconds ~/ 1000;
  List<String> get tags => List.unmodifiable(_tags);
  List<String> get presetTags => List.unmodifiable(_presetTags);
  List<String> get customTags => List.unmodifiable(_customTags);
  List<String> get allAvailableTags =>
      List.unmodifiable([..._presetTags, ..._customTags]);
  DateTime? get startTime => _startTime;
  String? get errorMessage => _errorMessage;

  double get countdownProgress {
    if (!_isCountdown || _countdownDurationMilliseconds <= 0) return 0.0;
    return (_elapsedMilliseconds / _countdownDurationMilliseconds)
        .clamp(0.0, 1.0);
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

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  void _enqueuePrefWrite(Future<void> Function(SharedPreferences prefs) task) {
    _prefsQueue = _prefsQueue.then((_) async {
      try {
        final prefs = await SharedPreferences.getInstance();
        await task(prefs);
      } catch (e) {
        debugPrint('写入本地偏好失败: $e');
      }
    });
  }

  /// 设置标签
  void setTags(List<String> tags) {
    _tags = List.from(tags);
    _errorMessage = null;
    if (_startTime != null) {
      _persistSession();
    }
    _safeNotify();
  }

  /// 添加自定义标签并持久化
  void addCustomTag(String rawTag) {
    final tag = rawTag.trim();
    if (tag.isEmpty) return;

    if (!_presetTags.contains(tag) && !_customTags.contains(tag)) {
      _customTags = [..._customTags, tag];
      _enqueuePrefWrite(
        (prefs) => prefs.setStringList(_prefCustomTags, _customTags),
      );
    }

    if (!_tags.contains(tag)) {
      _tags = [..._tags, tag];
    }
    _errorMessage = null;
    if (_startTime != null) {
      _persistSession();
    }
    _safeNotify();
  }

  /// 移除持久化的自定义标签
  void removeCustomTag(String tag) {
    if (!_customTags.contains(tag)) return;
    _customTags = _customTags.where((item) => item != tag).toList();
    _enqueuePrefWrite(
      (prefs) => prefs.setStringList(_prefCustomTags, _customTags),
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

  /// 绑定记录保存成功回调（用于跨页同步刷新）。
  void setOnRecordSaved(VoidCallback? callback) {
    _onRecordSaved = callback;
  }

  /// 从本地偏好设置恢复模式、倒计时时长、常亮设置、自定义标签及未完成会话。
  Future<void> loadPreferences() async {
    try {
      await _prefsQueue;
      final prefs = await SharedPreferences.getInstance();
      if (_disposed) return;

      final savedCustomTags = prefs.getStringList(_prefCustomTags);
      final savedKeepScreenOn = prefs.getBool(_prefKeepScreenOn);
      var changed = false;

      if (savedCustomTags != null) {
        _customTags = List<String>.from(savedCustomTags);
        changed = true;
      }

      if (savedKeepScreenOn != null && savedKeepScreenOn != _keepScreenOn) {
        _keepScreenOn = savedKeepScreenOn;
        changed = true;
        unawaited(_onKeepScreenOnChanged(_keepScreenOn));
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
          _tags = List<String>.from(
            prefs.getStringList(_prefSessionTags) ?? const <String>[],
          );
          _isRunning = prefs.getBool(_prefSessionIsRunning) ?? false;
          final resumeMs = prefs.getInt(_prefSessionResumeMs);
          _resumeTime = resumeMs != null
              ? DateTime.fromMillisecondsSinceEpoch(resumeMs)
              : null;
          _wasRestoredFromSession = true;
          changed = true;

          if (_isRunning && _resumeTime != null) {
            final diff = DateTime.now().difference(_resumeTime!).inMilliseconds;
            _elapsedMilliseconds =
                _accumulatedMilliseconds + (diff > 0 ? diff : 0);
            if (_isCountdown &&
                _elapsedMilliseconds >= _countdownDurationMilliseconds) {
              _elapsedMilliseconds = _countdownDurationMilliseconds;
              _safeNotify();
              unawaited(_completeCountdown());
              return;
            }
            _startPeriodicTimer();
            _scheduleCountdownReminderIfNeeded();
          } else {
            _isRunning = false;
            _resumeTime = null;
            _elapsedMilliseconds = _accumulatedMilliseconds;
          }
        }
      }

      if (changed) _safeNotify();
    } catch (e) {
      debugPrint('加载偏好设置失败: $e');
    }
  }

  void _saveModeAndDurationPreferences() {
    final isCountdown = _isCountdown;
    final seconds = _countdownDurationMilliseconds ~/ 1000;
    _enqueuePrefWrite((prefs) async {
      await prefs.setBool(_prefIsCountdown, isCountdown);
      await prefs.setInt(_prefCountdownSeconds, seconds);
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
      await prefs.remove(_prefSessionTags);
    });
  }

  void _scheduleCountdownReminderIfNeeded() {
    if (!_isCountdown) return;
    final remainingMs =
        (_countdownDurationMilliseconds - _elapsedMilliseconds)
            .clamp(0, _countdownDurationMilliseconds);
    if (remainingMs <= 0) return;
    final triggerAt = DateTime.now().add(Duration(milliseconds: remainingMs));
    unawaited(_onScheduleNotification(triggerAt));
  }

  /// 切换正计时和倒计时模式。
  void setCountdownMode(bool enabled) {
    if (_isRunning || _startTime != null) return;
    _isCountdown = enabled;
    _elapsedMilliseconds = 0;
    _errorMessage = null;
    _safeNotify();
    _saveModeAndDurationPreferences();
  }

  /// 设置倒计时目标时长。
  void setCountdownDuration(int seconds) {
    if (_isRunning || _startTime != null || seconds <= 0) return;
    _countdownDurationMilliseconds = seconds * 1000;
    _errorMessage = null;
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

    _startTime = DateTime.now();
    _resumeTime = _startTime;
    _accumulatedMilliseconds = 0;
    _elapsedMilliseconds = 0;
    _isRunning = true;
    _errorMessage = null;

    _startPeriodicTimer();
    _persistSession();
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
          DateTime.now().difference(_resumeTime!).inMilliseconds;
    }
    _resumeTime = null;
    _elapsedMilliseconds = _accumulatedMilliseconds;

    _persistSession();
    unawaited(_onCancelNotification());
    _safeNotify();
  }

  /// 继续计时器
  void resumeTimer() {
    if (_isRunning || _startTime == null) return;

    _isRunning = true;
    _resumeTime = DateTime.now();

    _startPeriodicTimer();
    _persistSession();
    _scheduleCountdownReminderIfNeeded();
    _safeNotify();
  }

  void _startPeriodicTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(
      const Duration(milliseconds: AppConstants.timerUpdateIntervalMs),
      (timer) {
        if (_disposed || _isCompletingCountdown || _isSaving) return;
        if (_resumeTime != null) {
          _elapsedMilliseconds = _accumulatedMilliseconds +
              DateTime.now().difference(_resumeTime!).inMilliseconds;
          if (_isCountdown &&
              _elapsedMilliseconds >= _countdownDurationMilliseconds) {
            _elapsedMilliseconds = _countdownDurationMilliseconds;
            unawaited(_completeCountdown());
            return;
          }
          _safeNotify();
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

    try {
      unawaited(_onCancelNotification());
      unawaited(_playCountdownAlert());
      final saved = await stopTimer();
      if (!_countdownCompleted.isClosed) {
        _countdownCompleted.add(saved);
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
        DateTime.now().difference(_resumeTime!).inMilliseconds;
    if (_isCountdown &&
        _elapsedMilliseconds >= _countdownDurationMilliseconds) {
      _elapsedMilliseconds = _countdownDurationMilliseconds;
      unawaited(_completeCountdown());
      return;
    }
    _safeNotify();
  }

  /// 停止计时器并保存记录
  Future<bool> stopTimer() async {
    if (_startTime == null || _isSaving) return false;

    _isSaving = true;
    _timer?.cancel();
    if (_isRunning && _resumeTime != null) {
      _elapsedMilliseconds = _accumulatedMilliseconds +
          DateTime.now().difference(_resumeTime!).inMilliseconds;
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

    final endTime = DateTime.now();

    final record = TimerRecord(
      startTime: _startTime!,
      endTime: endTime,
      duration: _elapsedMilliseconds ~/ 1000,
      tags: _tags.isEmpty ? null : List.from(_tags),
      date: TimeFormatter.formatDate(_startTime!),
    );

    try {
      await _databaseService.insertRecord(record);
      _errorMessage = null;
      _reset();
      _onRecordSaved?.call();
      return true;
    } catch (e, stackTrace) {
      _errorMessage = '保存记录失败: $e';
      if (kDebugMode) {
        print('保存记录失败: $e');
        print(stackTrace);
      }
      _safeNotify();
      return false;
    } finally {
      _isSaving = false;
    }
  }

  void _reset() {
    _timer?.cancel();
    _startTime = null;
    _resumeTime = null;
    _accumulatedMilliseconds = 0;
    _elapsedMilliseconds = 0;
    _isRunning = false;
    _tags = [];
    _errorMessage = null;
    _clearSession();
    unawaited(_onCancelNotification());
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
    _countdownCompleted.close();
    super.dispose();
  }
}
