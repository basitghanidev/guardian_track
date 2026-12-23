import 'package:flutter/material.dart';

/// Strict 4px spacing scale defined in DESIGN.md.
abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double x2l = 24;
  static const double x3l = 32;
}

/// Strict corner-radius hierarchy defined in DESIGN.md.
abstract final class AppRadii {
  static const double xs = 4;
  static const double sm = 6;
  static const double md = 10;
  static const double pill = 999;

  static const BorderRadius smAll = BorderRadius.all(Radius.circular(sm));
  static const BorderRadius mdAll = BorderRadius.all(Radius.circular(md));
}

/// Helper for tabular numerals on telemetry, coordinates, speeds, and clocks.
abstract final class AppTypography {
  static TextStyle numeric(
    TextStyle base, {
    FontWeight? fontWeight,
    double? fontSize,
    Color? color,
    double? letterSpacing,
  }) {
    return base.copyWith(
      fontWeight: fontWeight,
      fontSize: fontSize,
      color: color,
      letterSpacing: letterSpacing,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }
}

/// Semantic color tokens for Light & Dark Precision Field Instrument themes.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.canvas,
    required this.surface,
    required this.sunken,
    required this.border,
    required this.borderStrong,
    required this.ink,
    required this.inkSecondary,
    required this.inkMuted,
    required this.accent,
    required this.accentSoft,
    required this.onAccent,
    required this.online,
    required this.offline,
    required this.sms,
    required this.danger,
  });

  final Color canvas;
  final Color surface;
  final Color sunken;
  final Color border;
  final Color borderStrong;
  final Color ink;
  final Color inkSecondary;
  final Color inkMuted;
  final Color accent;
  final Color accentSoft;
  final Color onAccent;
  final Color online;
  final Color offline;
  final Color sms;
  final Color danger;

  static const AppPalette light = AppPalette(
    canvas: Color(0xFFF5F6F4),
    surface: Color(0xFFFFFFFF),
    sunken: Color(0xFFECEEEB),
    border: Color(0xFFD7DBD6),
    borderStrong: Color(0xFFB9C0B7),
    ink: Color(0xFF111613),
    inkSecondary: Color(0xFF4C554F),
    inkMuted: Color(0xFF636D66),
    accent: Color(0xFF0B6E5B),
    accentSoft: Color(0xFFE3F1ED),
    onAccent: Color(0xFFFFFFFF),
    online: Color(0xFF157347),
    offline: Color(0xFF8F5E00),
    sms: Color(0xFF0B5E8A),
    danger: Color(0xFFB42318),
  );

  static const AppPalette dark = AppPalette(
    canvas: Color(0xFF0E1110),
    surface: Color(0xFF151A18),
    sunken: Color(0xFF1C221F),
    border: Color(0xFF262E2A),
    borderStrong: Color(0xFF38433D),
    ink: Color(0xFFECEFED),
    inkSecondary: Color(0xFFA6B0AA),
    inkMuted: Color(0xFF88938D),
    accent: Color(0xFF34C6A6),
    accentSoft: Color(0xFF14302A),
    onAccent: Color(0xFF0B1512),
    online: Color(0xFF47C483),
    offline: Color(0xFFE3B341),
    sms: Color(0xFF58B4E3),
    danger: Color(0xFFF26D61),
  );

  @override
  AppPalette copyWith({
    Color? canvas,
    Color? surface,
    Color? sunken,
    Color? border,
    Color? borderStrong,
    Color? ink,
    Color? inkSecondary,
    Color? inkMuted,
    Color? accent,
    Color? accentSoft,
    Color? onAccent,
    Color? online,
    Color? offline,
    Color? sms,
    Color? danger,
  }) {
    return AppPalette(
      canvas: canvas ?? this.canvas,
      surface: surface ?? this.surface,
      sunken: sunken ?? this.sunken,
      border: border ?? this.border,
      borderStrong: borderStrong ?? this.borderStrong,
      ink: ink ?? this.ink,
      inkSecondary: inkSecondary ?? this.inkSecondary,
      inkMuted: inkMuted ?? this.inkMuted,
      accent: accent ?? this.accent,
      accentSoft: accentSoft ?? this.accentSoft,
      onAccent: onAccent ?? this.onAccent,
      online: online ?? this.online,
      offline: offline ?? this.offline,
      sms: sms ?? this.sms,
      danger: danger ?? this.danger,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      sunken: Color.lerp(sunken, other.sunken, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderStrong: Color.lerp(borderStrong, other.borderStrong, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      inkSecondary: Color.lerp(inkSecondary, other.inkSecondary, t)!,
      inkMuted: Color.lerp(inkMuted, other.inkMuted, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      online: Color.lerp(online, other.online, t)!,
      offline: Color.lerp(offline, other.offline, t)!,
      sms: Color.lerp(sms, other.sms, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
    );
  }
}

extension AppPaletteContext on BuildContext {
  AppPalette get palette =>
      Theme.of(this).extension<AppPalette>() ??
      (Theme.of(this).brightness == Brightness.dark
          ? AppPalette.dark
          : AppPalette.light);
}

/// Cohesive Material 3 theme system for GuardianTrack (Precision Field Instrument).
abstract final class AppTheme {
  // Legacy static aliases retained for compatibility where BuildContext is absent.
  static const Color navy = Color(0xFF111613);
  static const Color navyLight = Color(0xFF1C221F);
  static const Color teal = Color(0xFF0B6E5B);
  static const Color tealBright = Color(0xFF34C6A6);
  static const Color sky = Color(0xFF0B5E8A);
  static const Color amber = Color(0xFF8F5E00);
  static const Color danger = Color(0xFFB42318);
  static const Color success = Color(0xFF157347);
  static const Color surfaceLight = Color(0xFFF5F6F4);
  static const Color surfaceDark = Color(0xFF0E1110);

  static ThemeData light() => _build(AppPalette.light, Brightness.light);
  static ThemeData dark() => _build(AppPalette.dark, Brightness.dark);

  static ThemeData _build(AppPalette p, Brightness brightness) {
    final scheme = ColorScheme(
      brightness: brightness,
      primary: p.accent,
      onPrimary: p.onAccent,
      secondary: p.ink,
      onSecondary: p.surface,
      tertiary: p.sms,
      onTertiary: Colors.white,
      error: p.danger,
      onError: Colors.white,
      surface: p.canvas,
      onSurface: p.ink,
      onSurfaceVariant: p.inkSecondary,
      outline: p.border,
      outlineVariant: p.border,
    );

    final textTheme = TextTheme(
      displaySmall: TextStyle(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.8,
        height: 1.15,
        color: p.ink,
      ),
      headlineSmall: TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
        height: 1.2,
        color: p.ink,
      ),
      titleLarge: TextStyle(
        fontSize: 19,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.35,
        height: 1.25,
        color: p.ink,
      ),
      titleMedium: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
        height: 1.3,
        color: p.ink,
      ),
      titleSmall: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.1,
        height: 1.35,
        color: p.ink,
      ),
      bodyLarge: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w400,
        height: 1.45,
        color: p.ink,
      ),
      bodyMedium: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 1.45,
        color: p.inkSecondary,
      ),
      bodySmall: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w400,
        height: 1.4,
        color: p.inkMuted,
      ),
      labelSmall: TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w500,
        color: p.inkMuted,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: p.canvas,
      textTheme: textTheme,
      extensions: [p],
      dividerTheme: DividerThemeData(
        color: p.border,
        thickness: 1,
        space: 1,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: p.surface,
        foregroundColor: p.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        shape: Border(bottom: BorderSide(color: p.border)),
        titleTextStyle: TextStyle(
          color: p.ink,
          fontSize: 17,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      cardTheme: CardThemeData(
        color: p.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.mdAll,
          side: BorderSide(color: p.border),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.mdAll,
          side: BorderSide(color: p.borderStrong),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AppRadii.md),
          ),
          side: BorderSide(color: p.border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.surface,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 13,
        ),
        labelStyle: TextStyle(color: p.inkSecondary, fontSize: 13.5),
        helperStyle: TextStyle(color: p.inkMuted, fontSize: 12),
        border: OutlineInputBorder(
          borderRadius: AppRadii.smAll,
          borderSide: BorderSide(color: p.borderStrong),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: AppRadii.smAll,
          borderSide: BorderSide(color: p.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: AppRadii.smAll,
          borderSide: BorderSide(color: p.accent, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: AppRadii.smAll,
          borderSide: BorderSide(color: p.danger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: AppRadii.smAll,
          borderSide: BorderSide(color: p.danger, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: p.accent,
          foregroundColor: p.onAccent,
          elevation: 0,
          minimumSize: const Size.fromHeight(44),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: 10,
          ),
          shape: RoundedRectangleBorder(borderRadius: AppRadii.smAll),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.1,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: p.ink,
          backgroundColor: p.surface,
          minimumSize: const Size.fromHeight(42),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: 10,
          ),
          side: BorderSide(color: p.borderStrong),
          shape: RoundedRectangleBorder(borderRadius: AppRadii.smAll),
          textStyle: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: p.accent,
          shape: RoundedRectangleBorder(borderRadius: AppRadii.smAll),
          textStyle: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return p.surface;
          return p.inkMuted;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return p.accent;
          return p.sunken;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return p.accent;
          return p.borderStrong;
        }),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.xs),
        ),
        side: BorderSide(color: p.borderStrong, width: 1.5),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: p.sunken,
        selectedColor: p.accentSoft,
        side: BorderSide(color: p.border),
        shape: RoundedRectangleBorder(borderRadius: AppRadii.smAll),
        labelStyle: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: p.ink,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      ),
      listTileTheme: ListTileThemeData(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.xs,
        ),
        iconColor: p.inkSecondary,
        titleTextStyle: TextStyle(
          color: p.ink,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
        subtitleTextStyle: TextStyle(
          color: p.inkSecondary,
          fontSize: 12.5,
          height: 1.35,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: brightness == Brightness.dark ? p.sunken : p.ink,
        contentTextStyle: TextStyle(
          color: brightness == Brightness.dark ? p.ink : p.surface,
          fontSize: 13.5,
          fontWeight: FontWeight.w500,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.smAll,
          side: brightness == Brightness.dark
              ? BorderSide(color: p.borderStrong)
              : BorderSide.none,
        ),
      ),
    );
  }
}
