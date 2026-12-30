import 'package:flutter/material.dart';

class ColorUtils {
  ColorUtils._();

  /// Curated, hue-ordered spectrum of 28 distinct opaque ARGB subject colors.
  /// Mid-tone luminance avoids near-black and near-white values so dots and
  /// borders stay legible across both dark and light themes.
  static const List<int> defaultSubjectColors = [
    // Reds, Crimson, Coral & Rose (4)
    0xFFD9383A, // Red
    0xFFB82647, // Crimson
    0xFFFF6F59, // Coral
    0xFFE85D88, // Rose

    // Oranges, Terracotta, Amber & Gold (4)
    0xFFF57C20, // Orange
    0xFFC96446, // Terracotta
    0xFFF0A202, // Amber
    0xFFD4A017, // Gold

    // Warm Yellow, Lime & Olive (3)
    0xFFE3C636, // Warm Yellow
    0xFF8BC34A, // Lime
    0xFF7A8F3A, // Olive

    // Emerald, Forest Green, Mint & Teal (4)
    0xFF2EA043, // Emerald
    0xFF2D6A4F, // Forest Green
    0xFF34C49B, // Mint
    0xFF00897B, // Teal

    // Cyan, Sky Blue, Cobalt/Royal Blue & Indigo (4)
    0xFF00A8C6, // Cyan
    0xFF3DA5E0, // Sky Blue
    0xFF2F64D4, // Cobalt / Royal Blue
    0xFF5352C4, // Indigo

    // Violet, Purple, Lavender, Magenta & Pink (5)
    0xFF7C4DFF, // Violet
    0xFF9B3FC4, // Purple
    0xFFA78BFA, // Lavender
    0xFFC9388D, // Magenta
    0xFFF06CA8, // Pink

    // Mid-tone Neutrals (4)
    0xFF9C8978, // Warm Taupe
    0xFF607D8B, // Slate Blue-Gray (YPT default 4284513675)
    0xFF8D6E63, // Dusty Brown
    0xFF6B7F82, // Muted Sage-Slate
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
