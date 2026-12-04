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
/// - 记录标签管理
/// - 自动保存完成的记录到数据库
///
/// 使用 [ChangeNotifier] 实现状态管理，UI 层通过 [Consumer] 或 [Provider.of] 监听状态变化。
class TimerProvider extends ChangeNotifier {
  TimerProvider({
    Future<void> Function()? playCountdownAlert,
    VoidCallback? onRecordSaved,
  })  : _playCountdownAlert =
            playCountdownAlert ?? AlertService.playCountdownFinished,
        _onRecordSaved = onRecordSaved;

  static const _prefIsCountdown = 'timer_is_countdown';
  static const _prefCountdownSeconds = 'timer_countdown_seconds';

  final Future<void> Function() _playCountdownAlert;
  VoidCallback? _onRecordSaved;
  bool _disposed = false;
  Timer? _timer;
  DateTime? _startTime;
  DateTime? _resumeTime; // 用于记录最近一次启动的时间
  int _accumulatedMilliseconds = 0; // 累计已走过的时间（在暂停时增加）
  int _elapsedMilliseconds = 0; // 视图显示的时间总计 = 累计 + 当前时间差
  int _countdownDurationMilliseconds = 25 * 60 * 1000;
  bool _isRunning = false;
  bool _isCountdown = false;
  bool _isSaving = false;
  bool _isCompletingCountdown = false;
  List<String> _tags = [];
  String? _errorMessage;
  final StreamController<bool> _countdownCompleted =
      StreamController<bool>.broadcast();

  /// 预制标签列表
  final List<String> _presetTags = AppConstants.presetTags;

  final DatabaseService _databaseService = DatabaseService.instance;

  // Getters

  /// 计时器是否正在运行
  bool get isRunning => _isRunning;

  /// 当前是否使用倒计时模式
  bool get isCountdown => _isCountdown;

  /// 倒计时结束事件，值表示记录是否保存成功。
  Stream<bool> get countdownCompleted => _countdownCompleted.stream;

  /// 倒计时设定时长（秒）
  int get countdownDurationSeconds => _countdownDurationMilliseconds ~/ 1000;

  Duration get countdownDuration =>
      Duration(milliseconds: _countdownDurationMilliseconds);

  /// 已过去的秒数
  int get elapsedSeconds => _elapsedMilliseconds ~/ 1000;

  /// 当前标签列表（返回不可修改的副本）
  List<String> get tags => List.unmodifiable(_tags);

  /// 预制标签列表（返回不可修改的副本）
  List<String> get presetTags => List.unmodifiable(_presetTags);

  /// 计时开始时间
  DateTime? get startTime => _startTime;

  /// 格式化后的时间显示字符串
  String get formattedTime {
    final milliseconds = _isCountdown
        ? (_countdownDurationMilliseconds - _elapsedMilliseconds)
            .clamp(0, _countdownDurationMilliseconds)
        : _elapsedMilliseconds;
    return TimeFormatter.formatTimerDisplay(milliseconds.toInt());
  }

  /// 错误信息
  String? get errorMessage => _errorMessage;

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  /// 设置标签
  ///
  /// 更新当前标签列表并通知监听器
  ///
  /// 参数:
  /// - [tags]: 新的标签列表
  void setTags(List<String> tags) {
    _tags = List.from(tags);
    _errorMessage = null;
    _safeNotify();
  }

  /// 绑定记录保存成功回调（用于跨页同步刷新）。
  void setOnRecordSaved(VoidCallback? callback) {
    _onRecordSaved = callback;
  }

  /// 从本地偏好设置恢复模式与倒计时时长。
  Future<void> loadPreferences() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_disposed || _isRunning || _startTime != null) return;
      final savedMode = prefs.getBool(_prefIsCountdown);
      final savedSeconds = prefs.getInt(_prefCountdownSeconds);
      var changed = false;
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
      if (changed) _safeNotify();
    } catch (e) {
      debugPrint('加载偏好设置失败: $e');
    }
  }

  Future<void> _savePreferences() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefIsCountdown, _isCountdown);
      await prefs.setInt(
        _prefCountdownSeconds,
        _countdownDurationMilliseconds ~/ 1000,
      );
    } catch (e) {
      debugPrint('保存偏好设置失败: $e');
    }
  }

  /// 切换正计时和倒计时模式。
  void setCountdownMode(bool enabled) {
    if (_isRunning || _startTime != null) return;
    _isCountdown = enabled;
    _elapsedMilliseconds = 0;
    _errorMessage = null;
    _safeNotify();
    unawaited(_savePreferences());
  }

  /// 设置倒计时目标时长。
  void setCountdownDuration(int seconds) {
    if (_isRunning || _startTime != null || seconds <= 0) return;
    _countdownDurationMilliseconds = seconds * 1000;
    _errorMessage = null;
    _safeNotify();
    unawaited(_savePreferences());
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
  ///
  /// 开始一个新的计时会话。如果计时器已经在运行，此方法不会有任何效果。
  /// 计时开始后，会定期更新 [_elapsedMilliseconds] 并通知监听器。
  void startTimer() {
    if (_isRunning) return;

    _startTime = DateTime.now();
    _resumeTime = _startTime;
    _accumulatedMilliseconds = 0;
    _elapsedMilliseconds = 0;
    _isRunning = true;
    _errorMessage = null;

    _startPeriodicTimer();
    _safeNotify();
  }

  /// 暂停计时器
  ///
  /// 暂停当前计时。如果计时器未在运行，此方法不会有任何效果。
  /// 暂停后计时器停止更新，但不会重置时间。
  void pauseTimer() {
    if (!_isRunning) return;

    _timer?.cancel();
    _isRunning = false;

    if (_resumeTime != null) {
      _accumulatedMilliseconds +=
          DateTime.now().difference(_resumeTime!).inMilliseconds;
    }
    _resumeTime = null;
    _elapsedMilliseconds = _accumulatedMilliseconds; // 同步一次显示时间

    _safeNotify();
  }

  /// 继续计时器
  ///
  /// 在暂停后继续计时。如果计时器已经在运行或未启动过，此方法不会有任何效果。
  void resumeTimer() {
    if (_isRunning || _startTime == null) return;

    _isRunning = true;
    _resumeTime = DateTime.now();

    _startPeriodicTimer();
    _safeNotify();
  }

  /// 启动周期性定时器
  ///
  /// 内部方法，用于启动定期更新时间的定时器。
  void _startPeriodicTimer() {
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
    if (_disposed || _isCompletingCountdown || _isSaving || _startTime == null) {
      return;
    }
    _isCompletingCountdown = true;
    _timer?.cancel();
    _isRunning = false;
    _resumeTime = null;
    _accumulatedMilliseconds = _countdownDurationMilliseconds;
    _elapsedMilliseconds = _countdownDurationMilliseconds;

    try {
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
  ///
  /// 停止当前计时会话，并将完成的记录保存到数据库。
  /// 若不足 1 秒则视为误触，直接重置且不写入数据库。
  /// 保存成功后重置计时器状态并触发跨页同步。
  ///
  /// 如果保存过程中发生错误，会设置 [_errorMessage] 并通知监听器，
  /// 但不会重置计时器状态，允许用户重试。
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
      // 通知监听器显示错误
      _safeNotify();
      return false;
    } finally {
      _isSaving = false;
    }
  }

  /// 重置计时器状态
  ///
  /// 清除所有计时器状态，恢复到初始状态。
  /// 这会取消计时器、清除时间、标签和错误信息。
  void _reset() {
    _timer?.cancel();
    _startTime = null;
    _resumeTime = null;
    _accumulatedMilliseconds = 0;
    _elapsedMilliseconds = 0;
    _isRunning = false;
    _tags = [];
    _errorMessage = null;
    _safeNotify();
  }

  /// 重置计时器（公共接口）
  ///
  /// 与 [_reset] 功能相同，但提供给外部调用的公共接口。
  void resetTimer() {
    _reset();
  }

  /// 清除错误信息
  ///
  /// 清除当前的错误状态。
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
