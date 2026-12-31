import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/network/connection_controller.dart';
import '../../core/theme/theme_palette.dart';
import '../../features/auth/auth_notifier.dart';

/// Calm, theme-safe placeholder shown on online-only screens when Desky is
/// offline or the server session has expired.
class OfflineSectionView extends ConsumerWidget {
  const OfflineSectionView({
    super.key,
    required this.sectionName,
    this.onRetry,
  });

  final String sectionName;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final connState = ref.watch(connectionControllerProvider);
    final palette = context.palette;
    final isExpired = connState.isSessionExpired;

    final icon = isExpired
        ? Icons.lock_clock_outlined
        : Icons.cloud_off_rounded;
    final title = isExpired ? 'Session expired' : "You're offline";
    final subtitle = isExpired
        ? 'Sign in again to resume syncing and view live data. Your saved offline sessions will be kept.'
        : 'Reconnect to view $sectionName. Your study timer still saves locally.';

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
            decoration: BoxDecoration(
              color: palette.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: palette.border),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 40,
                  color: palette.primary,
                ),
                const SizedBox(height: 14),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 20),
                if (isExpired)
                  ElevatedButton.icon(
                    onPressed: () => ref.read(authStateProvider.notifier).logout(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: palette.primary,
                      foregroundColor: Theme.of(context).colorScheme.onPrimary,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                    ),
                    icon: const Icon(Icons.login_rounded, size: 18),
                    label: const Text(
                      'Sign in again',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  )
                else
                  ElevatedButton.icon(
                    onPressed: connState.isProbing
                        ? null
                        : () {
                            if (onRetry != null) {
                              onRetry!();
                            } else {
                              ref
                                  .read(connectionControllerProvider.notifier)
                                  .probeNow();
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: palette.primary,
                      foregroundColor: Theme.of(context).colorScheme.onPrimary,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                    ),
                    icon: connState.isProbing
                        ? SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Theme.of(context).colorScheme.onPrimary,
                            ),
                          )
                        : const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text(
                      'Retry',
                      style: TextStyle(fontWeight: FontWeight.w700),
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
