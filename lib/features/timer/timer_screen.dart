import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/localization/app_translation.dart';
import 'timer_notifier.dart';
import 'widgets/timer_display.dart';
import 'widgets/subject_management_dialog.dart';
import 'offline_sync_notifier.dart';
import 'focus_mode_notifier.dart';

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
    final timerState = ref.watch(timerNotifierProvider);
    final notifier = ref.read(timerNotifierProvider.notifier);
    final t = ref.watch(appTranslationProvider);
    final palette = context.palette;

    final currentSubjectColor =
        timerState.currentSubject?.color ?? palette.primary;

    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isCompact = constraints.maxHeight < 300;
            final horizontalPad = isCompact ? 12.0 : 20.0;
            final headerVerticalPad = isCompact ? 6.0 : 12.0;
            final totalTimeFontSize = isCompact ? 15.0 : 20.0;
            final headerGap = isCompact ? 8.0 : 24.0;
            final chipGap = isCompact ? 4.0 : 8.0;
            final statusSlotHeight = isCompact ? 28.0 : 44.0;
            final actionSpacing = isCompact
                ? 8.0
                : (MediaQuery.sizeOf(context).height < 560 ? 8.0 : 36.0);

            final timerCenterContent = Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: isCompact ? MainAxisSize.min : MainAxisSize.max,
              children: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: TimerDisplay(
                        elapsedMs: timerState.isPaused
                            ? timerState.sessionRestMs
                            : timerState.sessionElapsedMs,
                        fontSize: 64,
                      ),
                    ),
                    // Fixed-height slot: the paused chip and the subject
                    // name have different heights, and without a reserved
                    // box the digits moved up or down when pausing.
                    SizedBox(
                      height: statusSlotHeight,
                      child: Center(
                        child: timerState.isPaused
                            ? Container(
                                padding: EdgeInsets.symmetric(
                                    horizontal: isCompact ? 12 : 16,
                                    vertical: isCompact ? 3 : 6),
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
                                    Icon(Icons.coffee_rounded,
                                        color: AppColors.resting,
                                        size: isCompact ? 14 : 16),
                                    const SizedBox(width: 6),
                                    Text(
                                      t.tr("study_rest_label",
                                          fallback: "Em Descanso"),
                                      style: TextStyle(
                                        color: AppColors.resting,
                                        fontWeight: FontWeight.w700,
                                        fontSize: isCompact ? 12 : 14,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            : timerState.currentSubject != null
                                // Bounded so a long name cannot push the
                                // timer block wider than the window.
                                ? ConstrainedBox(
                                    constraints:
                                        const BoxConstraints(maxWidth: 320),
                                    child: Text(
                                      timerState.currentSubject!.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: currentSubjectColor,
                                        fontWeight: FontWeight.w600,
                                        fontSize: isCompact ? 14 : 16,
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
                SizedBox(height: actionSpacing),

                // Timer Action Buttons
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (!timerState.isRunning && !timerState.isPaused) ...[
                          ElevatedButton.icon(
                            onPressed: timerState.currentSubject == null
                                ? null
                                : () => notifier.startStudy(),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: currentSubjectColor,
                              disabledBackgroundColor: context.appSurfaceLight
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
                              color: timerState.currentSubject == null
                                  ? context.appTextMuted
                                  : Theme.of(context).colorScheme.onPrimary,
                              size: 28,
                            ),
                            label: Text(
                              t.tr("start", fallback: "START").toUpperCase(),
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: timerState.currentSubject == null
                                    ? context.appTextMuted
                                    : Theme.of(context).colorScheme.onPrimary,
                              ),
                            ),
                          ),
                        ],
                        if (timerState.isRunning) ...[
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
                                t.tr('pause', fallback: 'PAUSE').toUpperCase(),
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
                                t.tr('stop', fallback: 'STOP').toUpperCase(),
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700)),
                          ),
                        ],
                        if (timerState.isPaused) ...[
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
                                t.tr('stop', fallback: 'STOP').toUpperCase(),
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
            );

            return Column(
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
                    padding: EdgeInsets.symmetric(
                      horizontal: horizontalPad,
                      vertical: headerVerticalPad,
                    ),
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
                                          fallback: 'Tempo de Estudo'),
                                      style: AppTextStyles.labelSmall.copyWith(
                                          color: context.appTextMuted,
                                          fontSize: isCompact ? 10 : null),
                                    ),
                                    SizedBox(height: isCompact ? 0 : 2),
                                    SizedBox(
                                      width: isCompact ? 88 : 120,
                                      child: Text(
                                        _formatTotalTime(
                                            timerState.todayTotalMs),
                                        maxLines: 1,
                                        softWrap: false,
                                        overflow: TextOverflow.visible,
                                        style: TextStyle(
                                          fontSize: totalTimeFontSize,
                                          fontWeight: FontWeight.w800,
                                          color: palette.textPrimary,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures()
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        SizedBox(width: headerGap),

                        Expanded(
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            reverse: true,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                // Mini-Player Floating Window Toggle
                                IconButton(
                                  tooltip: t.tr('mini_player',
                                      fallback: 'Mini-Player Flutuante'),
                                  visualDensity: isCompact
                                      ? VisualDensity.compact
                                      : VisualDensity.standard,
                                  padding: isCompact
                                      ? EdgeInsets.zero
                                      : const EdgeInsets.all(8.0),
                                  constraints: isCompact
                                      ? const BoxConstraints(
                                          minWidth: 32, minHeight: 32)
                                      : null,
                                  icon: Icon(
                                    Icons.picture_in_picture_alt_rounded,
                                    size: isCompact ? 18 : 24,
                                    color: palette.textSecondary,
                                  ),
                                  onPressed: () => ref
                                      .read(focusModeProvider.notifier)
                                      .toggleMiniPlayer(),
                                ),
                                SizedBox(width: chipGap),

                                // Subject Selector Badge
                                InkWell(
                                  onTap: () {
                                    SubjectManagementDialog.show(
                                      context,
                                      subjects: timerState.subjects,
                                      selectedSubject:
                                          timerState.currentSubject,
                                      onSelectSubject: (subject) =>
                                          notifier.selectSubject(subject),
                                      onCreateSubject: (title, colorInt) =>
                                          notifier.createSubject(
                                              title, colorInt),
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
                                    padding: EdgeInsets.symmetric(
                                      horizontal: isCompact ? 10 : 14,
                                      vertical: isCompact ? 4 : 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: currentSubjectColor.withValues(
                                          alpha: 0.2),
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                          color: currentSubjectColor,
                                          width: 1.5),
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
                                          constraints: BoxConstraints(
                                              maxWidth: isCompact ? 120 : 220),
                                          child: Text(
                                            timerState.currentSubject?.title ??
                                                t.tr('timer_study_subject',
                                                    fallback:
                                                        'Selecionar Matéria'),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              // Subject names read like every other label;
                                              // the dot and border keep the subject colour.
                                              color: context.appTextPrimary,
                                              fontWeight: FontWeight.w700,
                                              fontSize: isCompact ? 12 : 13,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        Icon(Icons.keyboard_arrow_down_rounded,
                                            color: currentSubjectColor,
                                            size: 16),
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
                        margin: EdgeInsets.fromLTRB(
                          isCompact ? 12 : 24,
                          isCompact ? 4 : 12,
                          isCompact ? 12 : 24,
                          0,
                        ),
                        padding: EdgeInsets.symmetric(
                          horizontal: isCompact ? 10 : 16,
                          vertical: isCompact ? 2 : 8,
                        ),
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
                                  Icon(Icons.cloud_off,
                                      color: AppColors.warning,
                                      size: isCompact ? 14 : 18),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      '${syncState.pendingCount} ${t.tr("pending", fallback: "pending")}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          color: AppColors.warning,
                                          fontSize: isCompact ? 11 : 13,
                                          fontWeight: FontWeight.w600),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            TextButton(
                              style: isCompact
                                  ? TextButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                      minimumSize: const Size(0, 28),
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 2),
                                    )
                                  : null,
                              onPressed: syncState.isSyncing
                                  ? null
                                  : () async {
                                      final res = await ref
                                          .read(offlineSyncNotifierProvider
                                              .notifier)
                                          .syncNow();
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              res.remaining == 0
                                                  ? t.tr('synchronized',
                                                      fallback: 'Sincronizado!')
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
                                          strokeWidth: 2,
                                          color: AppColors.warning),
                                    )
                                  : Text(
                                      t.tr('refresh_sync', fallback: 'Sync'),
                                      style: TextStyle(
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
                    child: isCompact
                        ? Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 4),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: timerCenterContent,
                            ),
                          )
                        : timerCenterContent,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
