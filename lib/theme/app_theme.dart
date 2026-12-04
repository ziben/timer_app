import 'package:flutter/material.dart';

class AppColors {
  static const canvas = Color(0xFFF1F4F8);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceMuted = Color(0xFFE8EDF3);
  static const ink = Color(0xFF142033);
  static const muted = Color(0xFF66758A);
  static const accent = Color(0xFF2D67F6);
  static const accentStrong = Color(0xFF1C4DC4);
  static const accentSoft = Color(0xFFDDE7FF);
  static const warm = Color(0xFFF2A93B);
  static const warmSoft = Color(0xFFFFE9C2);
  static const success = Color(0xFF2B9A68);
  static const successSoft = Color(0xFFDDF4E9);
  static const danger = Color(0xFFD94F5C);
  static const dangerSoft = Color(0xFFFDE2E5);
  static const line = Color(0xFFDCE3EC);
}

@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.canvas,
    required this.surface,
    required this.surfaceMuted,
    required this.ink,
    required this.muted,
    required this.accent,
    required this.accentStrong,
    required this.accentSoft,
    required this.warm,
    required this.warmSoft,
    required this.success,
    required this.successSoft,
    required this.danger,
    required this.dangerSoft,
    required this.line,
    required this.glassTint,
    required this.glassHighlight,
    required this.glassShadow,
    required this.orbPrimary,
    required this.orbSecondary,
    required this.overviewBg,
    required this.overviewFg,
    required this.overviewMuted,
  });

  final Color canvas;
  final Color surface;
  final Color surfaceMuted;
  final Color ink;
  final Color muted;
  final Color accent;
  final Color accentStrong;
  final Color accentSoft;
  final Color warm;
  final Color warmSoft;
  final Color success;
  final Color successSoft;
  final Color danger;
  final Color dangerSoft;
  final Color line;
  final Color glassTint;
  final Color glassHighlight;
  final Color glassShadow;
  final Color orbPrimary;
  final Color orbSecondary;
  final Color overviewBg;
  final Color overviewFg;
  final Color overviewMuted;

  static const light = AppPalette(
    canvas: AppColors.canvas,
    surface: AppColors.surface,
    surfaceMuted: AppColors.surfaceMuted,
    ink: AppColors.ink,
    muted: AppColors.muted,
    accent: AppColors.accent,
    accentStrong: AppColors.accentStrong,
    accentSoft: AppColors.accentSoft,
    warm: AppColors.warm,
    warmSoft: AppColors.warmSoft,
    success: AppColors.success,
    successSoft: AppColors.successSoft,
    danger: AppColors.danger,
    dangerSoft: AppColors.dangerSoft,
    line: AppColors.line,
    glassTint: Colors.white,
    glassHighlight: Color(0x6BFFFFFF),
    glassShadow: Color(0x1A000000),
    orbPrimary: Color(0x332D67F6),
    orbSecondary: Color(0x2EF2A93B),
    overviewBg: AppColors.ink,
    overviewFg: Colors.white,
    overviewMuted: Color(0xB3FFFFFF),
  );

  static const dark = AppPalette(
    canvas: Color(0xFF0B111C),
    surface: Color(0xFF141D2C),
    surfaceMuted: Color(0xFF1D293D),
    ink: Color(0xFFF1F5FA),
    muted: Color(0xFF94A3B8),
    accent: Color(0xFF5A8BFF),
    accentStrong: Color(0xFF8AB0FF),
    accentSoft: Color(0xFF1C2E4F),
    warm: Color(0xFFF5B74F),
    warmSoft: Color(0xFF3A2D18),
    success: Color(0xFF3CC285),
    successSoft: Color(0xFF143527),
    danger: Color(0xFFEB6B77),
    dangerSoft: Color(0xFF3C1C22),
    line: Color(0xFF243147),
    glassTint: Color(0xFF1A2639),
    glassHighlight: Color(0x38FFFFFF),
    glassShadow: Color(0x47000000),
    orbPrimary: Color(0x385A8BFF),
    orbSecondary: Color(0x29F5B74F),
    overviewBg: Color(0xFF1A2740),
    overviewFg: Color(0xFFF1F5FA),
    overviewMuted: Color(0xB3F1F5FA),
  );

  @override
  AppPalette copyWith({
    Color? canvas,
    Color? surface,
    Color? surfaceMuted,
    Color? ink,
    Color? muted,
    Color? accent,
    Color? accentStrong,
    Color? accentSoft,
    Color? warm,
    Color? warmSoft,
    Color? success,
    Color? successSoft,
    Color? danger,
    Color? dangerSoft,
    Color? line,
    Color? glassTint,
    Color? glassHighlight,
    Color? glassShadow,
    Color? orbPrimary,
    Color? orbSecondary,
    Color? overviewBg,
    Color? overviewFg,
    Color? overviewMuted,
  }) {
    return AppPalette(
      canvas: canvas ?? this.canvas,
      surface: surface ?? this.surface,
      surfaceMuted: surfaceMuted ?? this.surfaceMuted,
      ink: ink ?? this.ink,
      muted: muted ?? this.muted,
      accent: accent ?? this.accent,
      accentStrong: accentStrong ?? this.accentStrong,
      accentSoft: accentSoft ?? this.accentSoft,
      warm: warm ?? this.warm,
      warmSoft: warmSoft ?? this.warmSoft,
      success: success ?? this.success,
      successSoft: successSoft ?? this.successSoft,
      danger: danger ?? this.danger,
      dangerSoft: dangerSoft ?? this.dangerSoft,
      line: line ?? this.line,
      glassTint: glassTint ?? this.glassTint,
      glassHighlight: glassHighlight ?? this.glassHighlight,
      glassShadow: glassShadow ?? this.glassShadow,
      orbPrimary: orbPrimary ?? this.orbPrimary,
      orbSecondary: orbSecondary ?? this.orbSecondary,
      overviewBg: overviewBg ?? this.overviewBg,
      overviewFg: overviewFg ?? this.overviewFg,
      overviewMuted: overviewMuted ?? this.overviewMuted,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceMuted: Color.lerp(surfaceMuted, other.surfaceMuted, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentStrong: Color.lerp(accentStrong, other.accentStrong, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
      warm: Color.lerp(warm, other.warm, t)!,
      warmSoft: Color.lerp(warmSoft, other.warmSoft, t)!,
      success: Color.lerp(success, other.success, t)!,
      successSoft: Color.lerp(successSoft, other.successSoft, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerSoft: Color.lerp(dangerSoft, other.dangerSoft, t)!,
      line: Color.lerp(line, other.line, t)!,
      glassTint: Color.lerp(glassTint, other.glassTint, t)!,
      glassHighlight: Color.lerp(glassHighlight, other.glassHighlight, t)!,
      glassShadow: Color.lerp(glassShadow, other.glassShadow, t)!,
      orbPrimary: Color.lerp(orbPrimary, other.orbPrimary, t)!,
      orbSecondary: Color.lerp(orbSecondary, other.orbSecondary, t)!,
      overviewBg: Color.lerp(overviewBg, other.overviewBg, t)!,
      overviewFg: Color.lerp(overviewFg, other.overviewFg, t)!,
      overviewMuted: Color.lerp(overviewMuted, other.overviewMuted, t)!,
    );
  }
}

extension AppPaletteX on BuildContext {
  AppPalette get palette =>
      Theme.of(this).extension<AppPalette>() ?? AppPalette.light;
}

ThemeData _buildThemeFromPalette(AppPalette palette, Brightness brightness) {
  final colorScheme = ColorScheme.fromSeed(
    seedColor: palette.accent,
    brightness: brightness,
  ).copyWith(
    primary: palette.accent,
    onPrimary: Colors.white,
    secondary: palette.warm,
    onSecondary: palette.ink,
    surface: palette.surface,
    onSurface: palette.ink,
    error: palette.danger,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: palette.canvas,
    fontFamily: 'sans',
    extensions: [palette],
    textTheme: TextTheme(
      headlineMedium: TextStyle(
        color: palette.ink,
        fontSize: 30,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.7,
      ),
      titleLarge: TextStyle(
        color: palette.ink,
        fontSize: 20,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
      ),
      titleMedium: TextStyle(
        color: palette.ink,
        fontSize: 16,
        fontWeight: FontWeight.w700,
      ),
      bodyLarge: TextStyle(
        color: palette.ink,
        fontSize: 16,
      ),
      bodyMedium: TextStyle(
        color: palette.muted,
        fontSize: 14,
      ),
      bodySmall: TextStyle(
        color: palette.muted,
        fontSize: 12,
      ),
      labelLarge: TextStyle(
        color: palette.ink,
        fontSize: 14,
        fontWeight: FontWeight.w700,
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      foregroundColor: palette.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    cardTheme: CardThemeData(
      color: palette.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.all(Radius.circular(22)),
        side: BorderSide(color: palette.line),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: palette.surface,
      border: OutlineInputBorder(
        borderRadius: const BorderRadius.all(Radius.circular(16)),
        borderSide: BorderSide(color: palette.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: const BorderRadius.all(Radius.circular(16)),
        borderSide: BorderSide(color: palette.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: const BorderRadius.all(Radius.circular(16)),
        borderSide: BorderSide(color: palette.accent, width: 2),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.transparent,
      elevation: 0,
      indicatorColor: palette.accentSoft,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected)
              ? palette.accentStrong
              : palette.muted,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          color: states.contains(WidgetState.selected)
              ? palette.accentStrong
              : palette.muted,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
  );
}

ThemeData buildAppTheme() =>
    _buildThemeFromPalette(AppPalette.light, Brightness.light);

ThemeData buildDarkAppTheme() =>
    _buildThemeFromPalette(AppPalette.dark, Brightness.dark);
