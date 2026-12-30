import 'package:flutter/material.dart';
import 'app_colors.dart';
import 'app_text_styles.dart';

class AppTheme {
  AppTheme._();

  static ThemeData get darkTheme => buildTheme(DeskyThemePalette.amoledLilac);

  static ThemeData buildTheme(DeskyThemePalette palette) {
    const String bodyFamily = AppTextStyles.fontText;
    return ThemeData(
      useMaterial3: true,
      brightness: palette.brightness,
      fontFamily: bodyFamily,
      fontFamilyFallback: AppTextStyles.fontFallbacks,
      textTheme: _resolvedTextTheme(
        (palette.isLight ? ThemeData.light() : ThemeData.dark()).textTheme,
        palette: palette,
        bodyFamily: bodyFamily,
      ),
      primaryTextTheme: _resolvedTextTheme(
        (palette.isLight ? ThemeData.light() : ThemeData.dark())
            .primaryTextTheme,
        palette: palette,
        bodyFamily: bodyFamily,
      ),
      scaffoldBackgroundColor: palette.background,
      colorScheme: (palette.isLight
              ? const ColorScheme.light()
              : const ColorScheme.dark())
          .copyWith(
        primary: palette.primary,
        onPrimary: palette.isLight ? Colors.white : Colors.black,
        primaryContainer: palette.primaryDark,
        onPrimaryContainer:
            palette.isLight ? palette.textPrimary : palette.primaryLight,
        secondary: palette.accent,
        onSecondary: palette.isLight ? Colors.white : Colors.black,
        secondaryContainer: palette.accentDark,
        onSecondaryContainer: palette.textPrimary,
        surface: palette.surface,
        onSurface: palette.textPrimary,
        surfaceContainerHighest: palette.surfaceLight,
        onSurfaceVariant: palette.textSecondary,
        outline: palette.outline,
        outlineVariant: palette.border,
        error: AppColors.error,
        onError: palette.isLight ? Colors.white : Colors.black,
      ),
      // The desktop scrollbar thumb used to be the 8px default, which users
      // reported as too narrow to grab with the mouse (issue #5). A thicker
      // thumb with a larger minimum length doubles the drag target.
      scrollbarTheme: ScrollbarThemeData(
        thickness: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.hovered) ||
                  states.contains(WidgetState.dragged)
              ? 14.0
              : 10.0,
        ),
        minThumbLength: 48,
        radius: const Radius.circular(7),
        crossAxisMargin: 2,
        mainAxisMargin: 2,
      ),
      cardTheme: CardThemeData(
        color: palette.card,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(16)),
          side: BorderSide(color: palette.border, width: 1),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.card,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(20)),
          side: BorderSide(color: palette.border, width: 1),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: palette.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: AppTextStyles.titleLarge.copyWith(
          color: palette.textPrimary,
        ),
      ),
      dividerTheme: DividerThemeData(
        color: palette.border,
        space: 1,
        thickness: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.surfaceLight,
        hintStyle: TextStyle(color: palette.textMuted, fontSize: 14),
        labelStyle: TextStyle(color: palette.textSecondary, fontSize: 14),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: palette.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: palette.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: palette.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.error),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: palette.primary,
          foregroundColor: palette.isLight ? Colors.white : Colors.black,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: palette.textPrimary,
          side: BorderSide(color: palette.border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: palette.primary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: palette.card,
        elevation: 4,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: palette.border),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: palette.card,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: palette.border),
        ),
        textStyle: TextStyle(color: palette.textPrimary, fontSize: 12),
      ),
      extensions: [
        DeskyThemeExtension(palette: palette),
      ],
    );
  }

  static TextTheme _resolvedTextTheme(
    TextTheme base, {
    required DeskyThemePalette palette,
    required String bodyFamily,
  }) {
    return base.apply(
      fontFamily: bodyFamily,
      fontFamilyFallback: AppTextStyles.fontFallbacks,
      bodyColor: palette.textPrimary,
      displayColor: palette.textPrimary,
    );
  }
}
