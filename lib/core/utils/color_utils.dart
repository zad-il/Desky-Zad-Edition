import 'package:flutter/material.dart';

class ColorUtils {
  ColorUtils._();

  /// Curated, high-distinction palette of 24 opaque ARGB subject colors.
  /// Every pair across all 276 combinations is separated by at least
  /// CIELAB ΔE76 >= 22.03 and CIEDE2000 >= 13.93, with relative luminance in
  /// [0.0699, 0.6852] so swatches stay clearly distinct and legible on all
  /// Dark, Dim, and Light themes.
  static const List<int> defaultSubjectColors = [
    0xFFE52222, // Crimson Red
    0xFF961D4A, // Deep Wine
    0xFFFF9E8A, // Soft Coral
    0xFFFF268B, // Hot Pink
    0xFFFF7700, // Vivid Orange
    0xFFA03E14, // Burnt Rust
    0xFFF5D800, // Golden Yellow
    0xFFD9911E, // Warm Caramel
    0xFF745240, // Cocoa Brown
    0xFF7CE600, // Fresh Lime
    0xFF00B871, // Emerald Green
    0xFF1B613B, // Forest Green
    0xFF00838F, // Deep Teal
    0xFF18D8F5, // Sky Cyan
    0xFF1A6BFF, // Cobalt Blue
    0xFF264B82, // Steel Navy
    0xFF9EB2FF, // Periwinkle
    0xFF4530C2, // Royal Indigo
    0xFFA024E8, // Vivid Violet
    0xFF752C7A, // Deep Plum
    0xFFF25CE8, // Orchid Magenta
    0xFF8F8A24, // Olive Gold
    0xFF647782, // Slate Gray
    0xFFC2B8AA, // Warm Stone
  ];

  static Color fromArgbInt(int argb) {
    if (argb == 0) return const Color(0xFFA78BFA);
    return Color(argb).withValues(alpha: 1.0);
  }

  static int toArgbInt(Color color) {
    return (color.a * 255).toInt() << 24 |
        (color.r * 255).toInt() << 16 |
        (color.g * 255).toInt() << 8 |
        (color.b * 255).toInt();
  }
}
