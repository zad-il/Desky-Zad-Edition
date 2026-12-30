import 'package:flutter/material.dart';

class ColorUtils {
  ColorUtils._();

  /// Curated, hue-ordered spectrum of 48 distinct opaque ARGB subject colors.
  /// Spans vivid tones, soft pastels, deep jewel tones, earthy/warm tones, and
  /// balanced neutrals while avoiding near-black and near-white extremes so
  /// dots and borders remain legible across both dark and light themes.
  static const List<int> defaultSubjectColors = [
    // Reds, Crimsons, Corals & Rose (6)
    0xFFA82032, // Ruby Jewel
    0xFFD9383A, // Classic Red
    0xFFC93A5A, // Crimson Rose
    0xFFFF6F59, // Vivid Coral
    0xFFF09283, // Soft Salmon Pastel
    0xFFE85D88, // Rose Pink

    // Oranges, Terracotta, Amber & Gold (6)
    0xFFC9512A, // Burnt Terracotta
    0xFFF57C20, // Vivid Orange
    0xFFE89056, // Warm Peach
    0xFFF0A202, // Rich Amber
    0xFFD4A017, // Antique Gold
    0xFFB38632, // Ochre Earth

    // Warm Yellows, Chartreuse, Lime & Olive (6)
    0xFFE8D16B, // Butter Yellow Pastel
    0xFFE3C636, // Warm Yellow
    0xFFAFC438, // Chartreuse
    0xFF8BC34A, // Fresh Lime
    0xFF7A8F3A, // Olive Green
    0xFF5D7A42, // Moss Earth

    // Emerald, Forest, Mint & Teal (6)
    0xFF2D6A4F, // Forest Jewel
    0xFF2EA043, // Emerald Green
    0xFF72C282, // Soft Sage Pastel
    0xFF34C49B, // Vivid Mint
    0xFF6BC7B8, // Seafoam Pastel
    0xFF00897B, // Deep Teal

    // Cyan, Sky, Azure, Cobalt & Royal Blue (6)
    0xFF0E7490, // Deep Cyan Jewel
    0xFF00A8C6, // Vivid Cyan
    0xFF6EC4DE, // Soft Aqua Pastel
    0xFF3DA5E0, // Sky Blue
    0xFF2F64D4, // Cobalt Blue
    0xFF24479C, // Royal Sapphire

    // Indigo, Violet, Purple, Plum & Lavender (6)
    0xFF4C4BB8, // Indigo Jewel
    0xFF6E6CD9, // Soft Periwinkle
    0xFF7C4DFF, // Vivid Violet
    0xFF9B3FC4, // Royal Purple
    0xFF6F3585, // Deep Plum Jewel
    0xFFA78BFA, // Lavender Pastel

    // Magenta, Orchid, Berry & Pink (6)
    0xFF9E2B6B, // Berry Jewel
    0xFFC9388D, // Vivid Magenta
    0xFFBA68C8, // Soft Orchid
    0xFFF06CA8, // Bubblegum Pink
    0xFFEBA0C1, // Blush Pastel
    0xFFB55D7A, // Dusty Rose

    // Balanced Mid-Tone Neutrals (6)
    0xFF8D6E63, // Dusty Brown
    0xFFA1816E, // Warm Clay
    0xFF9C8978, // Warm Taupe
    0xFF7E8476, // Stone Olive
    0xFF6B7F82, // Muted Sage-Slate
    0xFF607D8B, // Slate Blue-Gray (YPT default 4284513675)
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
