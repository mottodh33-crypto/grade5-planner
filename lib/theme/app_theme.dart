import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_text_styles.dart';
import 'app_tokens.dart';

/// 내츄럴(기본) / 화이트 / 블랙 / 민트 모드 공용 플랫 디자인 테마.
abstract final class AppTheme {
  static ThemeData get natural =>
      _buildTheme(AppPalette.natural, Brightness.light);

  static ThemeData get dark => _buildTheme(AppPalette.dark, Brightness.dark);

  static ThemeData get light => _buildTheme(AppPalette.light, Brightness.light);

  static ThemeData get mint => _buildTheme(AppPalette.mint, Brightness.light);

  static ThemeData fromMode(AppThemeMode mode) {
    switch (mode) {
      case AppThemeMode.natural:
        return natural;
      case AppThemeMode.light:
        return light;
      case AppThemeMode.dark:
        return dark;
      case AppThemeMode.mint:
        return mint;
    }
  }

  static ThemeData _buildTheme(AppPalette palette, Brightness brightness) {
    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: palette.primary,
      onPrimary: palette.onPrimary,
      secondary: palette.primary,
      onSecondary: palette.onPrimary,
      error: palette.textPrimary,
      onError: palette.surface,
      surface: palette.surface,
      onSurface: palette.textPrimary,
      outline: palette.border,
    );

    final baseShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.control),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      extensions: <ThemeExtension<dynamic>>[palette],
      scaffoldBackgroundColor: palette.background,
      dividerColor: palette.border,
      splashFactory: kIsWeb ? NoSplash.splashFactory : InkRipple.splashFactory,
      highlightColor: palette.primary.withValues(alpha: 0.10),
      splashColor: palette.primary.withValues(alpha: 0.14),
      appBarTheme: AppBarTheme(
        backgroundColor: palette.background,
        foregroundColor: palette.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleSpacing: AppSpacing.screenHorizontal,
        titleTextStyle: AppTextStyles.titleWith(palette.textPrimary),
      ),
      cardTheme: CardThemeData(
        color: palette.surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: BorderSide(color: palette.border, width: 1),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: BorderSide(color: palette.border, width: 1),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AppRadius.card),
          ),
          side: BorderSide(color: palette.border, width: 1),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: palette.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.control),
          side: BorderSide(color: palette.border, width: 1),
        ),
        textStyle: AppTextStyles.bodyWith(palette.textPrimary),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: BorderSide(color: palette.border, width: 1),
        ),
        headerBackgroundColor: palette.surface,
        headerForegroundColor: palette.textPrimary,
        dividerColor: palette.border,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: palette.primary,
          foregroundColor: palette.onPrimary,
          elevation: 0,
          shadowColor: Colors.transparent,
          minimumSize: const Size(0, AppSpacing.buttonMinHeight),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.cardPadding,
            vertical: AppSpacing.innerGap,
          ),
          shape: baseShape,
          textStyle: AppTextStyles.bodySemiBoldWith(palette.onPrimary),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: palette.primary,
          foregroundColor: palette.onPrimary,
          elevation: 0,
          shadowColor: Colors.transparent,
          minimumSize: const Size(0, AppSpacing.buttonMinHeight),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.cardPadding,
            vertical: AppSpacing.innerGap,
          ),
          shape: baseShape,
          textStyle: AppTextStyles.bodySemiBoldWith(palette.onPrimary),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: palette.surface,
          foregroundColor: palette.textPrimary,
          elevation: 0,
          shadowColor: Colors.transparent,
          side: BorderSide(color: palette.border, width: 1),
          minimumSize: const Size(0, AppSpacing.buttonMinHeight),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.cardPadding,
            vertical: AppSpacing.innerGap,
          ),
          shape: baseShape,
          textStyle: AppTextStyles.bodySemiBoldWith(palette.textPrimary),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: palette.primary,
          minimumSize: const Size(0, AppSpacing.buttonMinHeight),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.cardPadding,
            vertical: AppSpacing.innerGap,
          ),
          shape: baseShape,
          textStyle: AppTextStyles.bodySemiBoldWith(palette.primary),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        backgroundColor: palette.textPrimary,
        contentTextStyle: AppTextStyles.bodyWith(palette.surface),
        actionTextColor: palette.primary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.control),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        hintStyle: AppTextStyles.bodyWith(palette.textMuted),
        labelStyle: AppTextStyles.bodyWith(palette.textSecondary),
        errorStyle: AppTextStyles.captionWith(palette.textPrimary).copyWith(
          fontWeight: FontWeight.w600,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.control),
          borderSide: BorderSide(color: palette.border, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.control),
          borderSide: BorderSide(color: palette.border, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.control),
          borderSide: BorderSide(color: palette.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.control),
          borderSide: BorderSide(color: palette.textPrimary, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.control),
          borderSide: BorderSide(color: palette.textPrimary, width: 1.5),
        ),
      ),
    );
  }
}
