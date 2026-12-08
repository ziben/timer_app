import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 串行化偏好设置读写队列，防止异步竞态覆盖。
class PreferencesRepository {
  Future<void> _queue = Future.value();

  Future<T?> read<T>(
    T? Function(SharedPreferences prefs) reader, {
    String debugContext = '读取偏好设置',
  }) async {
    try {
      await _queue;
      final prefs = await SharedPreferences.getInstance();
      return reader(prefs);
    } catch (e) {
      debugPrint('$debugContext失败: $e');
      return null;
    }
  }

  Future<void> enqueueWrite(
    Future<void> Function(SharedPreferences prefs) writer, {
    String debugContext = '保存偏好设置',
  }) {
    _queue = _queue.then((_) async {
      try {
        final prefs = await SharedPreferences.getInstance();
        await writer(prefs);
      } catch (e) {
        debugPrint('$debugContext失败: $e');
      }
    });
    return _queue;
  }

  Future<void> flush() => _queue;
}
