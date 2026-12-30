import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/localization/app_translation.dart';
import 'timer_notifier.dart';
import 'widgets/timer_display.dart';
import 'widgets/subject_management_dialog.dart';
import 'offline_sync_notifier.dart';

class TimerScreen extends ConsumerWidget {
  /// Identifies the top bar in tests, which assert it spans the window so the
  /// bar cannot be centred by its own content.
  static const Key headerKey = ValueKey('timer-header');

  const TimerScreen({super.key});

  String _formatTotalTime(int ms) {
    final totalSecs = ms ~/ 1000;
    final h = totalSecs ~/ 3600;
    final m = (totalSecs % 3600) ~/ 60;
    final s = totalSecs % 60;
    if (h > 0) {
      return '${h}h ${m}m';
    }
    if (m > 0) {
      return '${m}m ${s}s';
    }
    return '${s}s';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isRunning =
        ref.watch(timerNotifierProvider.select((s) => s.isRunning));
    final isPaused =
        ref.watch(timerNotifierProvider.select((s) => s.isPaused));
    final currentSubject =
        ref.watch(timerNotifierProvider.select((s) => s.currentSubject));
    final subjects =
        ref.watch(timerNotifierProvider.select((s) => s.subjects));
    final notifier = ref.read(timerNotifierProvider.notifier);
    final t = ref.watch(appTranslationProvider);
    final palette = context.palette;

    final currentSubjectColor = currentSubject?.color ?? palette.primary;

    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        child: Column(
          children: [
            // Top Header - Study Time & Subject Selector
            //
            // The bar is full width on purpose: a Container without a width in a
            // centred Column shrinks to its content and gets centred, so a longer
            // subject name used to shift the whole bar sideways. The subject chip
            // is bounded below for the same reason.
            SizedBox(
              width: double.infinity,
              child: Container(
                key: TimerScreen.headerKey,
                color: palette.surface,
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Total time: fixed width and tabular figures so 0s -> 1h 23m does not
                            // push the controls sideways.
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  t.tr('today_total_study_time',
                                      fallback: 'Total Time Today'),
                                  style: AppTextStyles.labelSmall
                                      .copyWith(color: context.appTextMuted),
                                ),
                                const SizedBox(height: 2),
                                SizedBox(
                                  width: 120,
                                  child: Consumer(
                                    builder: (context, ref, _) {
                                      final todaySeconds = ref.watch(
                                        timerNotifierProvider.select(
                                            (s) => s.todayTotalMs ~/ 1000),
                                      );
                                      return Text(
                                        _formatTotalTime(todaySeconds * 1000),
                                        maxLines: 1,
                                        softWrap: false,
                                        overflow: TextOverflow.visible,
                                        style: TextStyle(
                                          fontSize: 20,
                                          fontWeight: FontWeight.w800,
                                          color: palette.textPrimary,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures()
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 24),

                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        reverse: true,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Subject Selector Badge
                            InkWell(
                              onTap: () {
                                final liveState =
                                    ref.read(timerNotifierProvider);
                                final activeElapsed =
                                    liveState.sessionElapsedMs -
                                        liveState.lastSyncedSessionElapsedMs;
                                SubjectManagementDialog.show(
                                  context,
                                  subjects: subjects,
                                  selectedSubject: currentSubject,
                                  activeSubjectId:
                                      (liveState.isRunning ||
                                              liveState.isPaused)
                                          ? liveState.currentSubject?.id
                                          : null,
                                  activeElapsedMs:
                                      activeElapsed > 0 ? activeElapsed : 0,
                                  onSelectSubject: (subject) =>
                                      notifier.selectSubject(subject),
                                  onCreateSubject: (title, colorInt) =>
                                      notifier.createSubject(title, colorInt),
                                  onUpdateSubject: (subject) =>
                                      notifier.updateSubject(subject),
                                  onArchiveSubject: (id, archive) =>
                                      notifier.archiveSubject(id, archive),
                                  onDeleteSubject: (id) =>
                                      notifier.deleteSubject(id),
                                );
                              },
                              borderRadius: BorderRadius.circular(20),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 6),
                                decoration: BoxDecoration(
                                  color: currentSubjectColor.withValues(
                                      alpha: 0.2),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                      color: currentSubjectColor, width: 1.5),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 8,
                                      height: 8,
                                      decoration: BoxDecoration(
                                        color: currentSubjectColor,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    // Bounded so a long subject name cannot widen
                                    // the bar; the chip truncates instead.
                                    ConstrainedBox(
                                      constraints:
                                          const BoxConstraints(maxWidth: 220),
                                      child: Text(
                                        currentSubject?.title ??
                                            t.tr('timer_study_subject',
                                                fallback: 'Select Subject'),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          // Subject names read like every other label;
                                          // the dot and border keep the subject colour.
                                          color: context.appTextPrimary,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Icon(Icons.keyboard_arrow_down_rounded,
                                        color: currentSubjectColor, size: 16),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Offline Sync Pending Banner
            if (ref.watch(offlineSyncNotifierProvider).hasPending) ...[
              Builder(
                builder: (context) {
                  final syncState = ref.watch(offlineSyncNotifierProvider);
                  return Container(
                    margin: const EdgeInsets.fromLTRB(24, 12, 24, 0),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppColors.warning.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.warning),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.cloud_off,
                                  color: AppColors.warning, size: 18),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  '${syncState.pendingCount} ${t.tr("pending", fallback: "pending")}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      color: AppColors.warning,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600),
                                ),
                              ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: syncState.isSyncing
                              ? null
                              : () async {
                                  final res = await ref
                                      .read(offlineSyncNotifierProvider
                                          .notifier)
                                      .syncNow();
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          res.remaining == 0
                                              ? t.tr('synchronized',
                                                  fallback: 'Synchronized!')
                                              : '${res.totalSynced} ${t.tr("sent", fallback: "sent")}, ${res.remaining} ${t.tr("pending_sentence", fallback: "pending.")}',
                                        ),
                                        backgroundColor: res.remaining == 0
                                            ? AppColors.success
                                            : AppColors.warning,
                                      ),
                                    );
                                  }
                                },
                          child: syncState.isSyncing
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: AppColors.warning),
                                )
                              : Text(
                                  t.tr('refresh_sync', fallback: 'Sync'),
                                  style: const TextStyle(
                                      color: AppColors.warning,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12),
                                ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],

            // Center Timer Area
            Expanded(
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Consumer(
                            builder: (context, ref, _) {
                              final elapsedMs = ref.watch(
                                timerNotifierProvider.select((s) => s.isPaused
                                    ? s.sessionRestMs
                                    : s.sessionElapsedMs),
                              );
                              return TimerDisplay(
                                elapsedMs: elapsedMs,
                                fontSize: 64,
                              );
                            },
                          ),
                        ),
                        // Fixed-height slot: the paused chip and the subject
                        // name have different heights, and without a reserved
                        // box the digits moved up or down when pausing.
                        SizedBox(
                          height: 44,
                          child: Center(
                            child: isPaused
                                ? Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 16, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: AppColors.resting
                                          .withValues(alpha: 0.18),
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                          color: AppColors.resting
                                              .withValues(alpha: 0.4)),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(Icons.coffee_rounded,
                                            color: AppColors.resting, size: 16),
                                        const SizedBox(width: 6),
                                        Text(
                                          t.tr("study_rest_label",
                                              fallback: "Resting"),
                                          style: const TextStyle(
                                            color: AppColors.resting,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 14,
                                          ),
                                        ),
                                      ],
                                    ),
                                  )
                                : currentSubject != null
                                    // Bounded so a long name cannot push the
                                    // timer block wider than the window.
                                    ? ConstrainedBox(
                                        constraints:
                                            const BoxConstraints(maxWidth: 320),
                                        child: Text(
                                          currentSubject.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: currentSubjectColor,
                                            fontWeight: FontWeight.w600,
                                            fontSize: 16,
                                          ),
                                        ),
                                      )
                                    : const SizedBox.shrink(),
                          ),
                        ),
                      ],
                    ),
                    // Keep the action reachable when the title bar leaves only
                    // 448 logical pixels: 36 px would overflow by exactly 28 px.
                    SizedBox(
                        height:
                            MediaQuery.sizeOf(context).height < 560 ? 8 : 36),

                    // Timer Action Buttons
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (!isRunning && !isPaused) ...[
                              ElevatedButton.icon(
                                onPressed: currentSubject == null
                                    ? null
                                    : () => notifier.startStudy(),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: currentSubjectColor,
                                  disabledBackgroundColor: context
                                      .appSurfaceLight
                                      .withValues(alpha: 0.4),
                                  disabledForegroundColor: context.appTextMuted,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 40, vertical: 16),
                                  fixedSize: const Size(296, 56),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(30)),
                                ),
                                icon: Icon(
                                  Icons.play_arrow_rounded,
                                  color: currentSubject == null
                                      ? context.appTextMuted
                                      : Theme.of(context).colorScheme.onPrimary,
                                  size: 28,
                                ),
                                label: Text(
                                  t
                                      .tr("start", fallback: "START")
                                      .toUpperCase(),
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: currentSubject == null
                                        ? context.appTextMuted
                                        : Theme.of(context)
                                            .colorScheme
                                            .onPrimary,
                                  ),
                                ),
                              ),
                            ],
                            if (isRunning) ...[
                              ElevatedButton.icon(
                                onPressed: () => notifier.pauseStudy(),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.resting,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 24, vertical: 16),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(30)),
                                ),
                                icon: const Icon(Icons.pause_rounded,
                                    color: Colors.white, size: 24),
                                label: Text(
                                    t
                                        .tr('pause', fallback: 'PAUSE')
                                        .toUpperCase(),
                                    style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w700)),
                              ),
                              const SizedBox(width: 16),
                              ElevatedButton.icon(
                                onPressed: () => notifier.stopStudy(),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.error,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 24, vertical: 16),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(30)),
                                ),
                                icon: const Icon(Icons.stop_rounded,
                                    color: Colors.white, size: 24),
                                label: Text(
                                    t
                                        .tr('stop', fallback: 'STOP')
                                        .toUpperCase(),
                                    style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w700)),
                              ),
                            ],
                            if (isPaused) ...[
                              ElevatedButton.icon(
                                onPressed: () => notifier.startStudy(),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: currentSubjectColor,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 24, vertical: 16),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(30)),
                                ),
                                icon: const Icon(Icons.play_arrow_rounded,
                                    color: Colors.white, size: 24),
                                label: Text(
                                    t
                                        .tr('restart', fallback: 'RESUME')
                                        .toUpperCase(),
                                    style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w700)),
                              ),
                              const SizedBox(width: 16),
                              ElevatedButton.icon(
                                onPressed: () => notifier.stopStudy(),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.error,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 24, vertical: 16),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(30)),
                                ),
                                icon: const Icon(Icons.stop_rounded,
                                    color: Colors.white, size: 24),
                                label: Text(
                                    t
                                        .tr('stop', fallback: 'STOP')
                                        .toUpperCase(),
                                    style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w700)),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
