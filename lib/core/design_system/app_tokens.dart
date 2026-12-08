import 'package:flutter/material.dart';

/// 应用级间距 Token。
class AppSpacing {
  const AppSpacing._();

  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double xxl = 32;
}

/// 应用级圆角 Token。
class AppRadius {
  const AppRadius._();

  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 22;
  static const double xxl = 28;
  static const double pill = 999;
}

/// 应用级动效时长与曲线 Token。
class AppMotion {
  const AppMotion._();

  static const Duration fast = Duration(milliseconds: 160);
  static const Duration standard = Duration(milliseconds: 220);
  static const Duration gentle = Duration(milliseconds: 320);
  static const Curve easeOut = Curves.easeOutCubic;
}

@immutable
class TagColorPair {
  const TagColorPair({required this.bg, required this.fg});

  final Color bg;
  final Color fg;
}

/// 高对比低饱和的稳定标签语义色板。
class AppTagColors {
  const AppTagColors._();

  static const List<TagColorPair> _lightPairs = [
    TagColorPair(bg: Color(0xFFDBEAFE), fg: Color(0xFF1D4ED8)), // 钴蓝
    TagColorPair(bg: Color(0xFFD1FAE5), fg: Color(0xFF047857)), // 翠绿
    TagColorPair(bg: Color(0xFFFEF3C7), fg: Color(0xFFB45309)), // 琥珀
    TagColorPair(bg: Color(0xFFE0E7FF), fg: Color(0xFF4338CA)), // 靛紫
    TagColorPair(bg: Color(0xFFCFFAFE), fg: Color(0xFF0E7490)), // 青碧
    TagColorPair(bg: Color(0xFFFFE4E6), fg: Color(0xFFBE123C)), // 玫红
    TagColorPair(bg: Color(0xFFFFEDD5), fg: Color(0xFFC2410C)), // 暖橙
    TagColorPair(bg: Color(0xFFE2E8F0), fg: Color(0xFF334155)), // 石青
  ];

  static const List<TagColorPair> _darkPairs = [
    TagColorPair(bg: Color(0xFF172554), fg: Color(0xFF93C5FD)),
    TagColorPair(bg: Color(0xFF064E3B), fg: Color(0xFF6EE7B7)),
    TagColorPair(bg: Color(0xFF451A03), fg: Color(0xFFFCD34D)),
    TagColorPair(bg: Color(0xFF1E1B4B), fg: Color(0xFFA5B4FC)),
    TagColorPair(bg: Color(0xFF083344), fg: Color(0xFF67E8F9)),
    TagColorPair(bg: Color(0xFF4C0519), fg: Color(0xFFFDA4AF)),
    TagColorPair(bg: Color(0xFF431407), fg: Color(0xFFFDBA74)),
    TagColorPair(bg: Color(0xFF1E293B), fg: Color(0xFFCBD5E1)),
  ];

  static const TagColorPair _mutedLight = TagColorPair(
    bg: Color(0xFFEBEEF3),
    fg: Color(0xFF475569),
  );
  static const TagColorPair _mutedDark = TagColorPair(
    bg: Color(0xFF1A2333),
    fg: Color(0xFF94A3B8),
  );

  static ({Color bg, Color fg}) resolve(String tag, Brightness brightness) {
    if (tag == '未分类' || tag.trim().isEmpty) {
      final pair = brightness == Brightness.dark ? _mutedDark : _mutedLight;
      return (bg: pair.bg, fg: pair.fg);
    }
    var hash = 2166136261;
    for (var i = 0; i < tag.length; i++) {
      hash ^= tag.codeUnitAt(i);
      hash = (hash * 16777619) & 0x7fffffff;
    }
    final pairs = brightness == Brightness.dark ? _darkPairs : _lightPairs;
    final pair = pairs[hash % pairs.length];
    return (bg: pair.bg, fg: pair.fg);
  }
}
