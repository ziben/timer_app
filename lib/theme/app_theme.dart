import 'package:flutter/material.dart';

class AppColors {
  static const dialAccent = Color(0xFF82F0D1);
  static const canvas = Color(0xFFF3F6FA);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceMuted = Color(0xFFEBEEF3);
  static const ink = Color(0xFF0F172A);
  static const muted = Color(0xFF53637A);
  static const accent = Color(0xFF2563EB);
  static const accentStrong = Color(0xFF1D4ED8);
  static const accentSoft = Color(0xFFDBEAFE);
  static const warm = Color(0xFFD97706);
  static const warmSoft = Color(0xFFFEF3C7);
  static const success = Color(0xFF059669);
  static const successSoft = Color(0xFFD1FAE5);
  static const danger = Color(0xFFE11D48);
  static const dangerSoft = Color(0xFFFFE4E6);
  static const line = Color(0xFFE2E8F0);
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
    glassHighlight: Color(0x88FFFFFF),
    glassShadow: Color(0x140F172A),
    orbPrimary: Color(0x162563EB),
    orbSecondary: Color(0x142BC7AC),
    overviewBg: Color(0xFF162441),
    overviewFg: Colors.white,
    overviewMuted: Color(0xB8FFFFFF),
  );

  static const dark = AppPalette(
    canvas: Color(0xFF090D16),
    surface: Color(0xFF111827),
    surfaceMuted: Color(0xFF1A2333),
    ink: Color(0xFFF8FAFC),
    muted: Color(0xFF94A3B8),
    accent: Color(0xFF3B82F6),
    accentStrong: Color(0xFF60A5FA),
    accentSoft: Color(0xFF172554),
    warm: Color(0xFFF59E0B),
    warmSoft: Color(0xFF451A03),
    success: Color(0xFF10B981),
    successSoft: Color(0xFF064E3B),
    danger: Color(0xFFF43F5E),
    dangerSoft: Color(0xFF4C0519),
    line: Color(0xFF1F2937),
    glassTint: Color(0xFF141D2E),
    glassHighlight: Color(0x28FFFFFF),
    glassShadow: Color(0x47000000),
    orbPrimary: Color(0x1E3B82F6),
    orbSecondary: Color(0x162BC7AC),
    overviewBg: Color(0xFF131C31),
    overviewFg: Color(0xFFF8FAFC),
    overviewMuted: Color(0xB8F8FAFC),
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
    extensions: [palette],
    textTheme: TextTheme(
      headlineMedium: TextStyle(
        color: palette.ink,
        fontSize: 28,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.6,
      ),
      titleLarge: TextStyle(
        color: palette.ink,
        fontSize: 20,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
      ),
      titleMedium: TextStyle(
        color: palette.ink,
        fontSize: 16,
        fontWeight: FontWeight.w700,
      ),
      bodyLarge: TextStyle(
        color: palette.ink,
        fontSize: 15,
      ),
      bodyMedium: TextStyle(
        color: palette.muted,
        fontSize: 13.5,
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
    dialogTheme: DialogThemeData(
      backgroundColor: palette.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.all(Radius.circular(28)),
        side: BorderSide(color: palette.line),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: palette.surface,
      border: OutlineInputBorder(
        borderRadius: const BorderRadius.all(Radius.circular(14)),
        borderSide: BorderSide(color: palette.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: const BorderRadius.all(Radius.circular(14)),
        borderSide: BorderSide(color: palette.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: const BorderRadius.all(Radius.circular(14)),
        borderSide: BorderSide(color: palette.accent, width: 1.8),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        backgroundColor: palette.surfaceMuted,
        foregroundColor: palette.muted,
        selectedBackgroundColor: palette.accentSoft,
        selectedForegroundColor: palette.accentStrong,
        side: BorderSide.none,
        minimumSize: const Size(0, 48),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 68,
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
