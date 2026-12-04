import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 应用主题模式管理（跟随系统 / 浅色 / 深色）。
class ThemeProvider extends ChangeNotifier {
  static const _prefThemeMode = 'app_theme_mode';

  ThemeMode _themeMode = ThemeMode.system;
  bool _disposed = false;
  Future<void> _prefsQueue = Future.value();

  ThemeMode get themeMode => _themeMode;

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  Future<void> loadPreferences() async {
    try {
      await _prefsQueue;
      final prefs = await SharedPreferences.getInstance();
      if (_disposed) return;
      final saved = prefs.getString(_prefThemeMode);
      final parsed = switch (saved) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        'system' => ThemeMode.system,
        _ => null,
      };
      if (parsed != null && parsed != _themeMode) {
        _themeMode = parsed;
        _safeNotify();
      }
    } catch (e) {
      debugPrint('加载主题偏好失败: $e');
    }
  }

  void _savePreference(ThemeMode mode) {
    _prefsQueue = _prefsQueue.then((_) async {
      try {
        final prefs = await SharedPreferences.getInstance();
        final value = switch (mode) {
          ThemeMode.light => 'light',
          ThemeMode.dark => 'dark',
          ThemeMode.system => 'system',
        };
        await prefs.setString(_prefThemeMode, value);
      } catch (e) {
        debugPrint('保存主题偏好失败: $e');
      }
    });
  }

  void setThemeMode(ThemeMode mode) {
    if (mode == _themeMode) return;
    _themeMode = mode;
    _safeNotify();
    _savePreference(mode);
  }

  void cycleThemeMode() {
    final next = switch (_themeMode) {
      ThemeMode.system => ThemeMode.light,
      ThemeMode.light => ThemeMode.dark,
      ThemeMode.dark => ThemeMode.system,
    };
    setThemeMode(next);
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
