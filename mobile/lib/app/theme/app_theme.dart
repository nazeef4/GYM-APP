import 'package:flutter/material.dart';

/// Design tokens — source of truth mirrored in docs/UI_UX_GUIDELINES.md §1.
abstract final class AppColors {
  // dark (default)
  static const bg = Color(0xFF0A0C10);
  static const surface = Color(0xFF141821);
  static const surfaceAlt = Color(0xFF1C2230);
  static const primary = Color(0xFF4F8CFF);
  static const primaryPressed = Color(0xFF3A76E6);
  static const accent = Color(0xFF22D3A6);
  static const muscleActive = Color(0xFFFF5C7A);
  static const warning = Color(0xFFF5A524);
  static const danger = Color(0xFFEF4444);
  static const textPrimary = Color(0xFFF2F4F8);
  static const textSecondary = Color(0xFF98A2B3);
  static const textMuted = Color(0xFF5C6675);
  static const border = Color(0xFF252C3B);

  // light theme
  static const lightBg = Color(0xFFF7F8FA);
  static const lightSurface = Color(0xFFFFFFFF);
  static const lightSurfaceAlt = Color(0xFFEEF1F5);
  static const lightPrimary = Color(0xFF2F6BEB);
  static const lightTextPrimary = Color(0xFF12151C);
  static const lightTextSecondary = Color(0xFF667085);
  static const lightBorder = Color(0xFFE4E7EC);
}

abstract final class AppSpacing {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;
}

abstract final class AppRadius {
  static const sm = 10.0;
  static const md = 14.0;
  static const lg = 20.0;
  static const pill = 999.0;
}

abstract final class AppDurations {
  static const fast = Duration(milliseconds: 180);
  static const normal = Duration(milliseconds: 240);
  static const slow = Duration(milliseconds: 320);
}

abstract final class AppFonts {
  static const display = 'SpaceGrotesk';
  static const body = 'Inter';
}

ThemeData buildAppTheme({required Brightness brightness}) {
  final isDark = brightness == Brightness.dark;
  final colors = _Tokens(
    bg: isDark ? AppColors.bg : AppColors.lightBg,
    surface: isDark ? AppColors.surface : AppColors.lightSurface,
    surfaceAlt: isDark ? AppColors.surfaceAlt : AppColors.lightSurfaceAlt,
    primary: isDark ? AppColors.primary : AppColors.lightPrimary,
    textPrimary: isDark ? AppColors.textPrimary : AppColors.lightTextPrimary,
    textSecondary: isDark ? AppColors.textSecondary : AppColors.lightTextSecondary,
    textMuted: isDark ? AppColors.textMuted : AppColors.lightTextSecondary,
    border: isDark ? AppColors.border : AppColors.lightBorder,
  );

  final base = ThemeData(
    brightness: brightness,
    useMaterial3: true,
    scaffoldBackgroundColor: colors.bg,
    colorScheme: ColorScheme(
      brightness: brightness,
      primary: colors.primary,
      onPrimary: Colors.white,
      secondary: AppColors.accent,
      onSecondary: Colors.black,
      error: AppColors.danger,
      onError: Colors.white,
      surface: colors.surface,
      onSurface: colors.textPrimary,
      onSurfaceVariant: colors.textSecondary,
      outline: colors.border,
      shadow: Colors.black,
      inverseSurface: colors.textPrimary,
      onInverseSurface: colors.bg,
      inversePrimary: colors.primary,
    ),
    fontFamily: AppFonts.body,
    splashFactory: InkRipple.splashFactory,
  );

  return base.copyWith(
    textTheme: _textTheme(colors.textPrimary, colors.textSecondary),
    appBarTheme: AppBarTheme(
      backgroundColor: colors.bg,
      surfaceTintColor: Colors.transparent,
      foregroundColor: colors.textPrimary,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: _textTheme(colors.textPrimary, colors.textSecondary)
          .titleLarge
          ?.copyWith(fontFamily: AppFonts.display, fontWeight: FontWeight.w600),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colors.surfaceAlt,
      hintStyle: TextStyle(color: colors.textMuted),
      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        borderSide: BorderSide(color: colors.primary, width: 1.4),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        borderSide: const BorderSide(color: AppColors.danger),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: colors.primary,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.sm)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: colors.textPrimary,
        minimumSize: const Size.fromHeight(48),
        side: BorderSide(color: colors.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.sm)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: colors.primary),
    ),
    bottomNavigationBarTheme: BottomNavigationBarThemeData(
      backgroundColor: colors.surface,
      selectedItemColor: colors.primary,
      unselectedItemColor: colors.textMuted,
      type: BottomNavigationBarType.fixed,
      elevation: 0,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: colors.surfaceAlt,
      contentTextStyle: TextStyle(color: colors.textPrimary),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.sm)),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: colors.primary),
    dividerTheme: DividerThemeData(color: colors.border, thickness: 1),
  );
}

class _Tokens {
  const _Tokens({
    required this.bg,
    required this.surface,
    required this.surfaceAlt,
    required this.primary,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.border,
  });
  final Color bg;
  final Color surface;
  final Color surfaceAlt;
  final Color primary;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color border;
}

TextTheme _textTheme(Color primary, Color secondary) {
  return TextTheme(
    displayLarge: TextStyle(fontSize: 34, fontWeight: FontWeight.w700, color: primary, height: 1.15),
    displayMedium: TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: primary, height: 1.2),
    headlineSmall: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: primary, height: 1.25),
    titleLarge: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: primary),
    titleMedium: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: primary),
    bodyLarge: TextStyle(fontSize: 16, fontWeight: FontWeight.w400, color: primary, height: 1.5),
    bodyMedium: TextStyle(fontSize: 14, fontWeight: FontWeight.w400, color: primary, height: 1.5),
    bodySmall: TextStyle(fontSize: 12, fontWeight: FontWeight.w400, color: secondary, height: 1.4),
    labelLarge: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: primary),
    labelSmall: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: secondary, letterSpacing: 0.4),
  );
}
