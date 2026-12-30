import 'package:flutter/material.dart';
import '../../core/theme/theme_palette.dart';
import 'classic_top_tabs.dart';

class AppShell extends StatelessWidget {
  final Widget child;
  final String currentRoute;

  const AppShell({
    super.key,
    required this.child,
    required this.currentRoute,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Scaffold(
      backgroundColor: palette.background,
      body: Column(
        children: [
          ClassicTopTabs(currentRoute: currentRoute),
          Expanded(child: child),
        ],
      ),
    );
  }
}
