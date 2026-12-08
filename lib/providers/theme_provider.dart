import 'dart:async';

import 'package:flutter/material.dart';

import '../data/repositories/preferences_repository.dart';

/// 应用主题模式管理（跟随系统 / 浅色 / 深色）。
class ThemeProvider extends ChangeNotifier {
  ThemeProvider({PreferencesRepository? preferencesRepository})
      : _prefsRepo = preferencesRepository ?? PreferencesRepository();

  static const _prefThemeMode = 'app_theme_mode';

  final PreferencesRepository _prefsRepo;
  ThemeMode _themeMode = ThemeMode.system;
  bool _disposed = false;

  ThemeMode get themeMode => _themeMode;

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  Future<void> loadPreferences() async {
    final saved = await _prefsRepo.read(
      (prefs) => prefs.getString(_prefThemeMode),
      debugContext: '加载主题偏好',
    );
    if (_disposed) return;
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
  }

  void _savePreference(ThemeMode mode) {
    final value = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    unawaited(
      _prefsRepo.enqueueWrite(
        (prefs) => prefs.setString(_prefThemeMode, value),
        debugContext: '保存主题偏好',
      ),
    );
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
