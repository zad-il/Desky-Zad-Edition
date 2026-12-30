import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/localization/app_translation.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_palette.dart';
import '../theme_notifier.dart';

class ThemeSelectionDialog extends ConsumerWidget {
  const ThemeSelectionDialog({super.key});

  static const _tiers = <(String, String)>[
    ('dark', 'Dark'),
    ('dim', 'Dim'),
    ('light', 'Light'),
  ];

  static Future<void> show(BuildContext context) {
    return showDialog(
      context: context,
      builder: (_) => const ThemeSelectionDialog(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(appTranslationProvider);
    final activeTheme = ref.watch(themeNotifierProvider);
    final themeNotifier = ref.read(themeNotifierProvider.notifier);

    final listChildren = <Widget>[];
    for (var i = 0; i < _tiers.length; i++) {
      final (tierId, tierLabel) = _tiers[i];
      final presets =
          DeskyThemePalette.presets.where((p) => p.tier == tierId).toList();
      if (presets.isEmpty) continue;

      if (i > 0) {
        listChildren.add(const SizedBox(height: 12));
      }
      listChildren.add(
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 6),
          child: Text(
            tierLabel,
            style: TextStyle(
              color: activeTheme.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
            ),
          ),
        ),
      );
      for (var j = 0; j < presets.length; j++) {
        if (j > 0) {
          listChildren.add(const SizedBox(height: 8));
        }
        final preset = presets[j];
        listChildren.add(
          _buildPresetTile(
            context: context,
            t: t,
            preset: preset,
            activeTheme: activeTheme,
            onTap: () => themeNotifier.setTheme(preset),
          ),
        );
      }
    }

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      backgroundColor: activeTheme.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: activeTheme.border),
      ),
      child: Container(
        width: 560,
        constraints: const BoxConstraints(maxHeight: 640),
        padding: const EdgeInsets.all(18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.palette_outlined,
                    color: activeTheme.primary, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t.tr('theme_appearance', fallback: 'Appearance & Theme'),
                        style: AppTextStyles.titleMedium.copyWith(
                          color: activeTheme.textPrimary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        t.tr('theme_appearance_desc',
                            fallback:
                                'Customize the visual palette and application colors'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: activeTheme.textSecondary, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.close, color: activeTheme.textMuted),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            Divider(color: activeTheme.border, height: 20),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: listChildren,
              ),
            ),
            const SizedBox(height: 14),
            Align(
              alignment: Alignment.centerRight,
              child: ElevatedButton(
                onPressed: () => Navigator.of(context).pop(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: activeTheme.primary,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
                child: Text(
                  t.tr('close_btn', fallback: 'Done'),
                  style: TextStyle(
                      color: Theme.of(context).colorScheme.onPrimary,
                      fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPresetTile({
    required BuildContext context,
    required AppTranslation t,
    required DeskyThemePalette preset,
    required DeskyThemePalette activeTheme,
    required VoidCallback onTap,
  }) {
    final isSelected = preset.id == activeTheme.id;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        // Tile chrome follows the ACTIVE palette so light presets do not look
        // like light-mode buttons inside a dark app; the swatches preview the
        // preset colors.
        decoration: BoxDecoration(
          color: activeTheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? activeTheme.primary : activeTheme.border,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: isSelected
                      ? activeTheme.primary
                      : activeTheme.textMuted,
                  width: 2,
                ),
                color: isSelected ? activeTheme.primary : Colors.transparent,
              ),
              child: isSelected
                  ? Icon(Icons.check,
                      size: 14,
                      color: Theme.of(context).colorScheme.onPrimary)
                  : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                t.tr(preset.nameKey, fallback: preset.id),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: activeTheme.textPrimary,
                  fontSize: 14,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(width: 8),
            // Color preview pills
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildColorSwatch(context, preset.background, 'BG'),
                const SizedBox(width: 4),
                _buildColorSwatch(context, preset.surfaceLight, 'Surface'),
                const SizedBox(width: 4),
                _buildColorSwatch(context, preset.primary, 'Primary',
                    isPrimary: true),
                const SizedBox(width: 4),
                _buildColorSwatch(context, preset.accent, 'Accent'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildColorSwatch(BuildContext context, Color color, String tooltip,
      {bool isPrimary = false}) {
    return Container(
      width: isPrimary ? 22 : 16,
      height: isPrimary ? 22 : 16,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: context.appBorder, width: 1),
        boxShadow: isPrimary
            ? [
                BoxShadow(
                  color: color.withValues(alpha: 0.4),
                  blurRadius: 6,
                  spreadRadius: 1,
                )
              ]
            : null,
      ),
    );
  }
}
