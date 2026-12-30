import 'package:flutter/material.dart';
import 'app_colors.dart';

/// Curated pre-installed Windows 10/11 fonts (zero bundled font files).
const List<({String label, String value})> kAppFontOptions = [
  // Sans-serif
  (label: 'System Default', value: ''),
  (label: 'Bahnschrift', value: 'Bahnschrift'),
  (label: 'Calibri', value: 'Calibri'),
  (label: 'Candara', value: 'Candara'),
  (label: 'Trebuchet MS', value: 'Trebuchet MS'),
  (label: 'Tahoma', value: 'Tahoma'),
  (label: 'Verdana', value: 'Verdana'),
  // Monospace
  (label: 'Consolas', value: 'Consolas'),
  (label: 'Courier New', value: 'Courier New'),
  // Serif
  (label: 'Georgia', value: 'Georgia'),
  (label: 'Cambria', value: 'Cambria'),
  (label: 'Palatino Linotype', value: 'Palatino Linotype'),
];

const Set<String> _validAppFonts = {
  '',
  'Bahnschrift',
  'Calibri',
  'Candara',
  'Trebuchet MS',
  'Tahoma',
  'Verdana',
  'Consolas',
  'Courier New',
  'Georgia',
  'Cambria',
  'Palatino Linotype',
};

String normalizeAppFont(String? value) {
  if (value == null) return '';
  return _validAppFonts.contains(value) ? value : '';
}

/// Returns `null` when System Default is selected so Flutter uses the OS font.
String? effectiveAppFontFamily(String? value) {
  final normalized = normalizeAppFont(value);
  return normalized.isEmpty ? null : normalized;
}

String appFontLabel(String? value) {
  final normalized = normalizeAppFont(value);
  for (final option in kAppFontOptions) {
    if (option.value == normalized) return option.label;
  }
  return 'System Default';
}

class AppTextStyles {
  AppTextStyles._();

  static const TextStyle displayLarge = TextStyle(
    fontSize: 32,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    height: 1.2,
  );

  static const TextStyle displayMedium = TextStyle(
    fontSize: 24,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    height: 1.25,
  );

  static const TextStyle titleLarge = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
    height: 1.3,
  );

  static const TextStyle titleMedium = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
    height: 1.35,
  );

  static const TextStyle bodyLarge = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
    height: 1.5,
  );

  static const TextStyle bodyMedium = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
    height: 1.5,
  );

  static const TextStyle labelSmall = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w500,
    color: AppColors.textMuted,
    height: 1.4,
  );

  // Digital Timer font style (uses system font with tabular figures)
  static const TextStyle timerDisplay = TextStyle(
    fontSize: 56,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    letterSpacing: 2.0,
    fontFeatures: [FontFeature.tabularFigures()],
  );
}
