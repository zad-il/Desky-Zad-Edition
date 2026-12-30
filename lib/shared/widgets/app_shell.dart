import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/theme_palette.dart';
import '../../features/timer/focus_mode_notifier.dart';
import 'app_title_bar.dart';
import 'classic_top_tabs.dart';

class AppShell extends ConsumerWidget {
  final Widget child;
  final String currentRoute;

  const AppShell({
    super.key,
    required this.child,
    required this.currentRoute,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isMiniPlayer =
        ref.watch(focusModeProvider.select((s) => s.isMiniPlayer));
    final palette = context.palette;

    return Scaffold(
      backgroundColor: palette.background,
      body: Column(
        children: [
          if (isMiniPlayer)
            const AppTitleBar(title: 'Desky')
          else
            ClassicTopTabs(currentRoute: currentRoute),
          Expanded(child: child),
        ],
      ),
    );
  }
}
