import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import '../../core/localization/app_translation.dart';
import '../../core/theme/theme_palette.dart';
import '../../core/theme/resolved_wallpaper.dart';
import '../../features/auth/auth_notifier.dart';
import 'global_theme_background.dart';
import '../../core/theme/resolved_surface.dart';
import '../../core/theme/theme_spec.dart';

class ClassicNavItemData {
  final String keyName;
  final String defaultTitle;
  final String route;
  final IconData fallbackIcon;
  final String? svgAsset;

  const ClassicNavItemData({
    required this.keyName,
    required this.defaultTitle,
    required this.route,
    required this.fallbackIcon,
    this.svgAsset,
  });
}

/// Top navigation tabs for the desktop shell.
class ClassicTopTabs extends ConsumerWidget {
  const ClassicTopTabs({
    super.key,
    required this.currentRoute,
    this.previewMode = false,
  });

  static const List<ClassicNavItemData> items = [
    ClassicNavItemData(
      keyName: 'bottom_home',
      defaultTitle: 'Cronômetro',
      route: '/home',
      fallbackIcon: Icons.timer,
      svgAsset: 'assets/icons/bottom_home_fill.svg',
    ),
    ClassicNavItemData(
      keyName: 'bottom_group',
      defaultTitle: 'Grupos',
      route: '/groups',
      fallbackIcon: Icons.group,
      svgAsset: 'assets/icons/bottom_group_fill.svg',
    ),
    ClassicNavItemData(
      keyName: 'ranking',
      defaultTitle: 'Rankings',
      route: '/ranks',
      fallbackIcon: Icons.leaderboard,
    ),
    ClassicNavItemData(
      keyName: 'profile',
      defaultTitle: 'Perfil',
      route: '/profile',
      fallbackIcon: Icons.person_outline,
    ),
  ];

  final String currentRoute;

  /// Renders demonstrative chrome without active-theme layers or actions.
  final bool previewMode;

  static const double height = 50;

  /// The tab that owns [route]; detail pages such as `/groups/12` light up
  /// their parent tab.
  static String? activeRouteFor(String route) {
    for (final item in items) {
      if (route == item.route || route.startsWith('${item.route}/')) {
        return item.route;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(appTranslationProvider);
    final palette = context.palette;
    final active = activeRouteFor(currentRoute);
    // Tema custom com navigation.transparent deixa o fundo global aparecer;
    // presets e carregamento continuam com a cor solida atual.
    final navigationTransparent =
        previewMode ? true : ref.watch(customNavigationTransparentProvider);

    final topSurfaceSpec = previewMode
        ? null
        : ref.watch(
            topBarSurfaceForScreenProvider(
              themeScreenIdForRoute(currentRoute),
            ),
          );
    return _topTabsGlass(
      surface: topSurfaceSpec,
      fallbackColor: palette.surface,
      child: AbsorbPointer(
        absorbing: previewMode,
        child: Container(
          height: height,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: navigationTransparent || topSurfaceSpec != null
                ? Colors.transparent
                : palette.surface,
            border: Border(bottom: BorderSide(color: palette.border)),
          ),
          child: Row(
            children: [
              Expanded(
                // Scrolls sideways when the window is too narrow for every tab.
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final item in items)
                        _TopTab(
                          key: ValueKey('classic-top-tab-${item.route}'),
                          item: item,
                          label:
                              t.tr(item.keyName, fallback: item.defaultTitle),
                          selected: item.route == active,
                          onTap: () => context.go(item.route),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                icon: Icon(Icons.logout_rounded,
                    color: palette.textMuted, size: 20),
                tooltip: t.tr('logout', fallback: 'Sair'),
                onPressed: () => ref.read(authStateProvider.notifier).logout(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Wraps the top tabs in the Theme Studio glass surface when the active
  /// spec defines a topBar surface. Presets keep the plain Container.
  Widget _topTabsGlass({
    required ThemeSurface? surface,
    required Color fallbackColor,
    required Widget child,
  }) {
    if (surface == null) return child;
    return ResolvedSurface.glassSurface(
      surface: surface,
      fallbackColor: fallbackColor,
      child: child,
    );
  }
}

class _TopTab extends StatelessWidget {
  const _TopTab({
    super.key,
    required this.item,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final ClassicNavItemData item;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final color = selected ? palette.primary : palette.textSecondary;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
      child: Material(
        color: selected
            ? palette.primary.withValues(alpha: 0.12)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (item.svgAsset != null)
                  SvgPicture.asset(
                    item.svgAsset!,
                    width: 18,
                    height: 18,
                    colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
                  )
                else
                  Icon(item.fallbackIcon, size: 18, color: color),
                const SizedBox(width: 6),
                Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 14,
                    color:
                        selected ? palette.textPrimary : palette.textSecondary,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
