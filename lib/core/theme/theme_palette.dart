import 'package:flutter/material.dart';

class DeskyThemePalette {
  final String id;
  final String nameKey;
  final String tier;
  final Color background;
  final Color surface;
  final Color surfaceLight;
  final Color card;
  final Color border;
  final Color primary;
  final Color primaryDark;
  final Color primaryLight;
  final Color accent;
  final Color accentDark;
  final Color outline;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color heatmapL1;
  final Color heatmapL2;
  final Color heatmapL3;
  final Color heatmapL4;
  final Brightness brightness;

  const DeskyThemePalette({
    required this.id,
    required this.nameKey,
    this.tier = 'dark',
    required this.background,
    required this.surface,
    required this.surfaceLight,
    required this.card,
    required this.border,
    required this.primary,
    required this.primaryDark,
    required this.primaryLight,
    required this.accent,
    required this.accentDark,
    required this.outline,
    this.textPrimary = const Color(0xFFEDE9F7),
    this.textSecondary = const Color(0xFFB8AECB),
    this.textMuted = const Color(0xFF978DAB),
    required this.heatmapL1,
    required this.heatmapL2,
    required this.heatmapL3,
    required this.heatmapL4,
    this.brightness = Brightness.dark,
  });

  DeskyThemePalette copy() => DeskyThemePalette(
        id: id,
        nameKey: nameKey,
        tier: tier,
        background: background,
        surface: surface,
        surfaceLight: surfaceLight,
        card: card,
        border: border,
        primary: primary,
        primaryDark: primaryDark,
        primaryLight: primaryLight,
        accent: accent,
        accentDark: accentDark,
        outline: outline,
        textPrimary: textPrimary,
        textSecondary: textSecondary,
        textMuted: textMuted,
        heatmapL1: heatmapL1,
        heatmapL2: heatmapL2,
        heatmapL3: heatmapL3,
        heatmapL4: heatmapL4,
        brightness: brightness,
      );

  bool get isLight => brightness == Brightness.light;

  // --- Tier 1: Soft Dark ---

  // 1. Soft Lilac (Default Brand Theme)
  static const DeskyThemePalette amoledLilac = DeskyThemePalette(
    id: 'amoled_lilac',
    nameKey: 'theme_amoled_lilac',
    tier: 'dark',
    background: Color(0xFF13111C),
    surface: Color(0xFF1A1726),
    surfaceLight: Color(0xFF262236),
    card: Color(0xFF1F1C2D),
    border: Color(0xFF312B44),
    primary: Color(0xFFA78BFA),
    primaryDark: Color(0xFF6D4CA7),
    primaryLight: Color(0xFFDDD6FE),
    accent: Color(0xFF7A9CC6),
    accentDark: Color(0xFF4E6E96),
    outline: Color(0xFF504270),
    textPrimary: Color(0xFFEDE9F7),
    textSecondary: Color(0xFFB8AECB),
    textMuted: Color(0xFF978DAB),
    heatmapL1: Color(0xFF221B35),
    heatmapL2: Color(0xFF3D2E63),
    heatmapL3: Color(0xFF6F52B5),
    heatmapL4: Color(0xFFA78BFA),
  );

  // 2. Midnight Navy
  static const DeskyThemePalette midnightNavy = DeskyThemePalette(
    id: 'midnight_navy',
    nameKey: 'theme_midnight_navy',
    tier: 'dark',
    background: Color(0xFF0E1522),
    surface: Color(0xFF141D2E),
    surfaceLight: Color(0xFF202D44),
    card: Color(0xFF192438),
    border: Color(0xFF2B3B59),
    primary: Color(0xFF5AB8F0),
    primaryDark: Color(0xFF0E76B5),
    primaryLight: Color(0xFFC2E6FA),
    accent: Color(0xFF6FA3F2),
    accentDark: Color(0xFF3160B8),
    outline: Color(0xFF2E4F82),
    textPrimary: Color(0xFFEBF4FC),
    textSecondary: Color(0xFFA4B5C9),
    textMuted: Color(0xFF8396AE),
    heatmapL1: Color(0xFF16263E),
    heatmapL2: Color(0xFF1F4B7A),
    heatmapL3: Color(0xFF3282BD),
    heatmapL4: Color(0xFF5AB8F0),
  );

  // 3. Forest Emerald
  static const DeskyThemePalette forestEmerald = DeskyThemePalette(
    id: 'forest_emerald',
    nameKey: 'theme_forest_emerald',
    tier: 'dark',
    background: Color(0xFF0E1814),
    surface: Color(0xFF14211C),
    surfaceLight: Color(0xFF20332C),
    card: Color(0xFF192923),
    border: Color(0xFF2C443B),
    primary: Color(0xFF4EC997),
    primaryDark: Color(0xFF197B57),
    primaryLight: Color(0xFFB8EED7),
    accent: Color(0xFF3EB8A4),
    accentDark: Color(0xFF176E61),
    outline: Color(0xFF245946),
    textPrimary: Color(0xFFE6F5EE),
    textSecondary: Color(0xFF9CC2B1),
    textMuted: Color(0xFF7CA392),
    heatmapL1: Color(0xFF162B23),
    heatmapL2: Color(0xFF205240),
    heatmapL3: Color(0xFF308F6A),
    heatmapL4: Color(0xFF4EC997),
  );

  // 4. Sunset Amber
  static const DeskyThemePalette sunsetAmber = DeskyThemePalette(
    id: 'sunset_amber',
    nameKey: 'theme_sunset_amber',
    tier: 'dark',
    background: Color(0xFF17120E),
    surface: Color(0xFF201913),
    surfaceLight: Color(0xFF2F251D),
    card: Color(0xFF261E17),
    border: Color(0xFF423327),
    primary: Color(0xFFEBA852),
    primaryDark: Color(0xFFA5651A),
    primaryLight: Color(0xFFF9DEBA),
    accent: Color(0xFFE08B5E),
    accentDark: Color(0xFFA44F27),
    outline: Color(0xFF6A4828),
    textPrimary: Color(0xFFF7F0E6),
    textSecondary: Color(0xFFC8B5A0),
    textMuted: Color(0xFFA5927E),
    heatmapL1: Color(0xFF2B2017),
    heatmapL2: Color(0xFF5C3B1A),
    heatmapL3: Color(0xFFA66B26),
    heatmapL4: Color(0xFFEBA852),
  );

  // --- Tier 2: Dim / Mid-Tone ---

  // 5. Nordic Frost
  static const DeskyThemePalette nordicFrost = DeskyThemePalette(
    id: 'nordic_frost',
    nameKey: 'theme_nordic_frost',
    tier: 'dim',
    background: Color(0xFF242933),
    surface: Color(0xFF2B313D),
    surfaceLight: Color(0xFF38404F),
    card: Color(0xFF303744),
    border: Color(0xFF454F61),
    primary: Color(0xFF88C0D0),
    primaryDark: Color(0xFF4C7E8E),
    primaryLight: Color(0xFFCBE4EB),
    accent: Color(0xFF81A1C1),
    accentDark: Color(0xFF4C6B8A),
    outline: Color(0xFF506378),
    textPrimary: Color(0xFFECEFF4),
    textSecondary: Color(0xFFC4CEDF),
    textMuted: Color(0xFFA4B0C4),
    heatmapL1: Color(0xFF2E3746),
    heatmapL2: Color(0xFF3D596B),
    heatmapL3: Color(0xFF5E92A8),
    heatmapL4: Color(0xFF88C0D0),
  );

  // 6. Dusk Rose
  static const DeskyThemePalette sakuraPastel = DeskyThemePalette(
    id: 'sakura_pastel',
    nameKey: 'theme_sakura_pastel',
    tier: 'dim',
    background: Color(0xFF28212E),
    surface: Color(0xFF302837),
    surfaceLight: Color(0xFF3E3447),
    card: Color(0xFF352C3D),
    border: Color(0xFF4E4059),
    primary: Color(0xFFEA98BA),
    primaryDark: Color(0xFFA64F75),
    primaryLight: Color(0xFFF7D1E1),
    accent: Color(0xFFC79BE3),
    accentDark: Color(0xFF82559E),
    outline: Color(0xFF6A456A),
    textPrimary: Color(0xFFF6EEF2),
    textSecondary: Color(0xFFD4BECD),
    textMuted: Color(0xFFB59FAE),
    heatmapL1: Color(0xFF36293D),
    heatmapL2: Color(0xFF633D5A),
    heatmapL3: Color(0xFFA8628A),
    heatmapL4: Color(0xFFEA98BA),
  );

  // 7. Warm Graphite
  static const DeskyThemePalette warmGraphite = DeskyThemePalette(
    id: 'warm_graphite',
    nameKey: 'theme_warm_graphite',
    tier: 'dim',
    background: Color(0xFF252423),
    surface: Color(0xFF2D2B2A),
    surfaceLight: Color(0xFF3C3937),
    card: Color(0xFF33302F),
    border: Color(0xFF4C4845),
    primary: Color(0xFFDF956D),
    primaryDark: Color(0xFF9B5633),
    primaryLight: Color(0xFFF3CEB9),
    accent: Color(0xFFA99E93),
    accentDark: Color(0xFF6E655D),
    outline: Color(0xFF66584E),
    textPrimary: Color(0xFFF2EEEA),
    textSecondary: Color(0xFFCFC6BE),
    textMuted: Color(0xFFB0A79E),
    heatmapL1: Color(0xFF332E2B),
    heatmapL2: Color(0xFF5E4538),
    heatmapL3: Color(0xFFA26A4D),
    heatmapL4: Color(0xFFDF956D),
  );

  // 8. Synth Twilight
  static const DeskyThemePalette cyberpunk = DeskyThemePalette(
    id: 'cyberpunk',
    nameKey: 'theme_cyberpunk',
    tier: 'dim',
    background: Color(0xFF231F30),
    surface: Color(0xFF2B263B),
    surfaceLight: Color(0xFF3A334F),
    card: Color(0xFF312B42),
    border: Color(0xFF4B4266),
    primary: Color(0xFFD890EC),
    primaryDark: Color(0xFF8E4CA3),
    primaryLight: Color(0xFFEFCBF8),
    accent: Color(0xFF6AD0DE),
    accentDark: Color(0xFF2E8391),
    outline: Color(0xFF684C82),
    textPrimary: Color(0xFFF2EDF7),
    textSecondary: Color(0xFFCBBBD9),
    textMuted: Color(0xFFAC9AC2),
    heatmapL1: Color(0xFF312744),
    heatmapL2: Color(0xFF5A3B73),
    heatmapL3: Color(0xFF9A5EB5),
    heatmapL4: Color(0xFFD890EC),
  );

  // --- Tier 3: Soft Light ---

  // 9. Daylight Lilac
  static const DeskyThemePalette daylightLilac = DeskyThemePalette(
    id: 'daylight_lilac',
    nameKey: 'theme_daylight_lilac',
    tier: 'light',
    brightness: Brightness.light,
    background: Color(0xFFF3F0F8),
    surface: Color(0xFFFAF8FC),
    surfaceLight: Color(0xFFEAE4F3),
    card: Color(0xFFF8F6FB),
    border: Color(0xFFD5CCE3),
    primary: Color(0xFF6A4BA3),
    primaryDark: Color(0xFF4C307D),
    primaryLight: Color(0xFFE4DCF2),
    accent: Color(0xFF4F6A91),
    accentDark: Color(0xFF354E70),
    outline: Color(0xFFB2A3CC),
    textPrimary: Color(0xFF211B2E),
    textSecondary: Color(0xFF4C4261),
    textMuted: Color(0xFF5E5374),
    heatmapL1: Color(0xFFE6DFF0),
    heatmapL2: Color(0xFFC2B2DC),
    heatmapL3: Color(0xFF9378BF),
    heatmapL4: Color(0xFF6A4BA3),
  );

  // 10. Porcelain Sky
  static const DeskyThemePalette porcelainSky = DeskyThemePalette(
    id: 'porcelain_sky',
    nameKey: 'theme_porcelain_sky',
    tier: 'light',
    brightness: Brightness.light,
    background: Color(0xFFEFF4F9),
    surface: Color(0xFFF7FAFD),
    surfaceLight: Color(0xFFE3ECF4),
    card: Color(0xFFF5F9FC),
    border: Color(0xFFC7D6E4),
    primary: Color(0xFF0F6396),
    primaryDark: Color(0xFF0A4A73),
    primaryLight: Color(0xFFD6EAF6),
    accent: Color(0xFF2D62C4),
    accentDark: Color(0xFF1D4491),
    outline: Color(0xFF9EB7CC),
    textPrimary: Color(0xFF112938),
    textSecondary: Color(0xFF334E61),
    textMuted: Color(0xFF466173),
    heatmapL1: Color(0xFFD9E8F3),
    heatmapL2: Color(0xFFA5C8E0),
    heatmapL3: Color(0xFF5B98BF),
    heatmapL4: Color(0xFF0F6396),
  );

  // 11. Warm Parchment
  static const DeskyThemePalette warmParchment = DeskyThemePalette(
    id: 'warm_parchment',
    nameKey: 'theme_warm_parchment',
    tier: 'light',
    brightness: Brightness.light,
    background: Color(0xFFF4EFE6),
    surface: Color(0xFFFAF6EE),
    surfaceLight: Color(0xFFE9E1D3),
    card: Color(0xFFF8F3EA),
    border: Color(0xFFD4C9B6),
    primary: Color(0xFF9E472A),
    primaryDark: Color(0xFF78331B),
    primaryLight: Color(0xFFF0D9CF),
    accent: Color(0xFF6B7854),
    accentDark: Color(0xFF4B5639),
    outline: Color(0xFFB8A890),
    textPrimary: Color(0xFF261E18),
    textSecondary: Color(0xFF52443A),
    textMuted: Color(0xFF65564B),
    heatmapL1: Color(0xFFEAE0D0),
    heatmapL2: Color(0xFFD9B69E),
    heatmapL3: Color(0xFFBD7E5E),
    heatmapL4: Color(0xFF9E472A),
  );

  // 12. Sage Linen
  static const DeskyThemePalette sageLinen = DeskyThemePalette(
    id: 'sage_linen',
    nameKey: 'theme_sage_linen',
    tier: 'light',
    brightness: Brightness.light,
    background: Color(0xFFEFF4F0),
    surface: Color(0xFFF7FAF7),
    surfaceLight: Color(0xFFE2EBE4),
    card: Color(0xFFF5F9F5),
    border: Color(0xFFC6D5CA),
    primary: Color(0xFF1F6B54),
    primaryDark: Color(0xFF144F3D),
    primaryLight: Color(0xFFD3E9E0),
    accent: Color(0xFF4D7366),
    accentDark: Color(0xFF345247),
    outline: Color(0xFF9CB5A6),
    textPrimary: Color(0xFF162922),
    textSecondary: Color(0xFF385248),
    textMuted: Color(0xFF4B655B),
    heatmapL1: Color(0xFFDCE8DF),
    heatmapL2: Color(0xFFA8CBB8),
    heatmapL3: Color(0xFF5F9E84),
    heatmapL4: Color(0xFF1F6B54),
  );

  static const List<DeskyThemePalette> presets = [
    // Dark
    amoledLilac,
    midnightNavy,
    forestEmerald,
    sunsetAmber,
    // Dim
    nordicFrost,
    sakuraPastel,
    warmGraphite,
    cyberpunk,
    // Light
    daylightLilac,
    porcelainSky,
    warmParchment,
    sageLinen,
  ];

  static DeskyThemePalette fromId(String? id) {
    if (id == null) return amoledLilac;
    return presets.firstWhere(
      (p) => p.id == id,
      orElse: () => amoledLilac,
    );
  }
}

@immutable
class DeskyThemeExtension extends ThemeExtension<DeskyThemeExtension> {
  final DeskyThemePalette palette;

  const DeskyThemeExtension({required this.palette});

  @override
  DeskyThemeExtension copyWith({DeskyThemePalette? palette}) {
    return DeskyThemeExtension(palette: palette ?? this.palette);
  }

  @override
  DeskyThemeExtension lerp(
      ThemeExtension<DeskyThemeExtension>? other, double t) {
    if (other is! DeskyThemeExtension) return this;
    return t < 0.5 ? this : other;
  }
}

extension DeskyThemeContext on BuildContext {
  DeskyThemePalette get palette =>
      Theme.of(this).extension<DeskyThemeExtension>()?.palette ??
      DeskyThemePalette.amoledLilac;

  Color get appBackground => palette.background;
  Color get appSurface => palette.surface;
  Color get appSurfaceLight => palette.surfaceLight;
  Color get appCard => palette.card;
  Color get appBorder => palette.border;
  Color get appPrimary => palette.primary;
  Color get appPrimaryDark => palette.primaryDark;
  Color get appPrimaryLight => palette.primaryLight;
  Color get appAccent => palette.accent;
  Color get appAccentDark => palette.accentDark;
  Color get appOutline => palette.outline;
  Color get appTextPrimary => palette.textPrimary;
  Color get appTextSecondary => palette.textSecondary;
  Color get appTextMuted => palette.textMuted;
  Color get appHeatmapL1 => palette.heatmapL1;
  Color get appHeatmapL2 => palette.heatmapL2;
  Color get appHeatmapL3 => palette.heatmapL3;
  Color get appHeatmapL4 => palette.heatmapL4;
}
