import 'package:flutter/material.dart';
import 'theme_palette.dart';
export 'theme_palette.dart';

class AppColors {
  AppColors._();

  /// Retrieve the active theme palette from BuildContext
  static DeskyThemePalette palette(BuildContext context) => context.palette;

  // Context-aware dynamic theme accessors
  static Color bg(BuildContext context) => context.appBackground;
  static Color surf(BuildContext context) => context.appSurface;
  static Color surfLight(BuildContext context) => context.appSurfaceLight;
  static Color crd(BuildContext context) => context.appCard;
  static Color brd(BuildContext context) => context.appBorder;
  static Color pri(BuildContext context) => context.appPrimary;
  static Color priDark(BuildContext context) => context.appPrimaryDark;
  static Color priLight(BuildContext context) => context.appPrimaryLight;
  static Color acc(BuildContext context) => context.appAccent;
  static Color accDark(BuildContext context) => context.appAccentDark;
  static Color outl(BuildContext context) => context.appOutline;
  static Color txtPrimary(BuildContext context) => context.appTextPrimary;
  static Color txtSecondary(BuildContext context) => context.appTextSecondary;
  static Color txtMuted(BuildContext context) => context.appTextMuted;

  // Default Dark Theme Colors — Soft Lilac
  static const Color background = Color(0xFF13111C);
  static const Color surface = Color(0xFF1A1726);
  static const Color surfaceLight = Color(0xFF262236);
  static const Color card = Color(0xFF1F1C2D);
  static const Color border = Color(0xFF312B44);

  // Brand Colors — Lilac/Lavender from logo background as Primary
  static const Color primary = Color(0xFFA78BFA); // Vibrant Lilac
  static const Color primaryDark = Color(0xFF6D4CA7);
  static const Color primaryLight = Color(0xFFDDD6FE);

  // Secondary / Accent — Slate Blue from the hourglass facets
  static const Color accent = Color(0xFF7A9CC6);
  static const Color accentDark = Color(0xFF4E6E96);
  static const Color flame = Color(0xFFFF6B6B);
  static const Color flameOrange = Color(0xFFFF9052);

  // Text Colors
  static const Color textPrimary = Color(0xFFEDE9F7); // Soft lilac-white
  static const Color textSecondary = Color(0xFFB8AECB);
  static const Color textMuted = Color(0xFF978DAB);

  // Status Colors
  static const Color success = Color(0xFF00E5A0);
  static const Color warning = Color(0xFFFFBE44);
  static const Color error = Color(0xFFFF5370);
  static const Color info = Color(0xFF4A7FB5);

  // Timer & Study States
  static const Color studying = Color(0xFFA78BFA);
  static const Color resting = Color(0xFFFFBE44);
  static const Color stopped = Color(0xFF685F7D);

  // Material 3 Semantic Tokens
  static const Color outline = Color(0xFF504270);
  static const Color lavender = Color(0xFFA78BFA);

  // Activity Heatmap / Calendar (Lavender Palette)
  static const Color heatmapL1 = Color(0xFF221B35);
  static const Color heatmapL2 = Color(0xFF3D2E63);
  static const Color heatmapL3 = Color(0xFF6F52B5);
  static const Color heatmapL4 = Color(0xFFA78BFA);
}
