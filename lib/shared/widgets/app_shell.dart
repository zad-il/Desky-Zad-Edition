import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/network/connection_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../features/auth/auth_notifier.dart';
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
    final palette = context.palette;
    final connState = ref.watch(connectionControllerProvider);
    final showBanner = connState.status != ConnectionStatus.online;
    final isExpired = connState.isSessionExpired;
    final accent = isExpired ? AppColors.error : AppColors.warning;

    return Scaffold(
      backgroundColor: palette.background,
      body: Column(
        children: [
          ClassicTopTabs(currentRoute: currentRoute),
          if (showBanner)
            Container(
              key: const ValueKey('app-connection-banner'),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.14),
                border: Border(
                  bottom: BorderSide(
                    color: accent.withValues(alpha: 0.45),
                  ),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    isExpired
                        ? Icons.lock_clock_outlined
                        : Icons.cloud_off_rounded,
                    size: 16,
                    color: palette.textPrimary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isExpired
                          ? 'Session expired — sign in again (saved sessions are kept)'
                          : 'Offline — Timer still saves locally',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: isExpired
                        ? () => ref.read(authStateProvider.notifier).logout()
                        : connState.isProbing
                            ? null
                            : () => ref
                                .read(connectionControllerProvider.notifier)
                                .probeNow(),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      minimumSize: const Size(0, 28),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: isExpired
                        ? Text(
                            'Sign in',
                            style: TextStyle(
                              color: palette.primary,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          )
                        : connState.isProbing
                            ? SizedBox(
                                width: 12,
                                height: 12,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: palette.primary,
                                ),
                              )
                            : Text(
                                'Retry',
                                style: TextStyle(
                                  color: palette.primary,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                ),
                              ),
                  ),
                ],
              ),
            ),
          Expanded(child: child),
        ],
      ),
    );
  }
}
