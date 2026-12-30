import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:desky/core/theme/app_colors.dart';
import 'package:desky/core/theme/app_theme.dart';

void main() {
  group('Theme Propagation Completeness Tests', () {
    test('all 12 presets have valid, non-transparent core colors', () {
      expect(DeskyThemePalette.presets.length, equals(12));
      for (final preset in DeskyThemePalette.presets) {
        expect(preset.primary.alpha, greaterThan(0));
        expect(preset.background.alpha, greaterThan(0));
        expect(preset.surface.alpha, greaterThan(0));
        expect(preset.card.alpha, greaterThan(0));
        expect(preset.border.alpha, equals(255));
        expect(preset.textPrimary.alpha, greaterThan(0));
        expect(preset.textSecondary.alpha, greaterThan(0));
        expect(preset.textMuted.alpha, greaterThan(0));
        expect(preset.heatmapL1.alpha, greaterThan(0));
        expect(preset.heatmapL2.alpha, greaterThan(0));
        expect(preset.heatmapL3.alpha, greaterThan(0));
        expect(preset.heatmapL4.alpha, greaterThan(0));
      }
    });

    test('each preset provides distinct primary and background colors', () {
      final lilac = DeskyThemePalette.amoledLilac;
      final emerald = DeskyThemePalette.forestEmerald;
      final amber = DeskyThemePalette.sunsetAmber;
      final navy = DeskyThemePalette.midnightNavy;
      final neon = DeskyThemePalette.cyberpunk;
      final sakura = DeskyThemePalette.sakuraPastel;
      final frost = DeskyThemePalette.nordicFrost;
      final graphite = DeskyThemePalette.warmGraphite;
      final parchment = DeskyThemePalette.warmParchment;
      final sage = DeskyThemePalette.sageLinen;

      expect(emerald.primary, isNot(equals(lilac.primary)));
      expect(amber.primary, isNot(equals(lilac.primary)));
      expect(navy.primary, isNot(equals(lilac.primary)));
      expect(neon.primary, isNot(equals(lilac.primary)));
      expect(sakura.primary, isNot(equals(lilac.primary)));
      expect(frost.primary, isNot(equals(lilac.primary)));
      expect(graphite.primary, isNot(equals(lilac.primary)));
      expect(parchment.primary, isNot(equals(lilac.primary)));
      expect(sage.primary, isNot(equals(lilac.primary)));

      expect(navy.background, isNot(equals(lilac.background)));
      expect(neon.card, isNot(equals(lilac.card)));
      expect(sakura.background, isNot(equals(lilac.background)));
      expect(frost.border, isNot(equals(lilac.border)));
      expect(graphite.background, isNot(equals(lilac.background)));
      expect(parchment.background, isNot(equals(lilac.background)));
      expect(sage.background, isNot(equals(lilac.background)));
    });

    testWidgets('DeskyThemeContext extensions return active palette across all presets', (tester) async {
      for (final preset in DeskyThemePalette.presets) {
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey(preset.id),
            theme: AppTheme.buildTheme(preset),
            home: Builder(
              builder: (context) {
                expect(context.palette.id, equals(preset.id));
                expect(context.appPrimary, equals(preset.primary));
                expect(context.appBackground, equals(preset.background));
                expect(context.appSurface, equals(preset.surface));
                expect(context.appCard, equals(preset.card));
                expect(context.appBorder, equals(preset.border));
                expect(context.appTextPrimary, equals(preset.textPrimary));
                expect(context.appTextSecondary, equals(preset.textSecondary));
                expect(context.appTextMuted, equals(preset.textMuted));
                expect(context.appHeatmapL1, equals(preset.heatmapL1));
                expect(context.appHeatmapL4, equals(preset.heatmapL4));
                return const SizedBox.shrink();
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
      }
    });
  });
}
