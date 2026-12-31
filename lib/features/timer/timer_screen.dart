import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/localization/app_translation.dart';
import '../../core/network/connection_controller.dart';
import '../../data/models/subject_model.dart';
import '../pomodoro/pomodoro_models.dart';
import '../pomodoro/pomodoro_notifier.dart';
import '../pomodoro/widgets/pomodoro_config_dialog.dart';
import '../settings/settings_notifier.dart';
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

  Color _foregroundFor(Color background) =>
      ThemeData.estimateBrightnessForColor(background) == Brightness.dark
          ? Colors.white
          : const Color(0xFF14121B);

  Widget _buildModeSwitcher({
    required BuildContext context,
    required bool isPomodoroEnabled,
    required int focusMinutes,
    required int shortBreakMinutes,
    required int cyclesBeforeLongBreak,
    required PomodoroNotifier pomoNotifier,
    required bool locked,
  }) {
    final isPomo = isPomodoroEnabled;
    final scheduleLabel =
        '$focusMinutes/$shortBreakMinutes · $cyclesBeforeLongBreak×';

    Widget modeButton({
      required String label,
      required bool selected,
      required VoidCallback onTap,
    }) {
      final selectedBg =
          context.appPrimary.withValues(alpha: locked ? 0.14 : 0.2);
      final selectedFg = locked
          ? context.appTextPrimary.withValues(alpha: 0.7)
          : context.appTextPrimary;
      final fg = selected
          ? selectedFg
          : (locked
              ? context.appTextMuted.withValues(alpha: 0.7)
              : context.appTextMuted);
      return InkWell(
        onTap: locked ? null : onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: selected ? selectedBg : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
            border: selected
                ? Border.all(
                    color: context.appPrimary
                        .withValues(alpha: locked ? 0.38 : 0.55),
                  )
                : null,
          ),
          child: Text(
            label,
            style: TextStyle(
              color: fg,
              fontSize: 12,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      );
    }

    final switcher = Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color:
            locked ? context.appSurface.withValues(alpha: 0.7) : context.appSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: locked
              ? context.appBorder.withValues(alpha: 0.7)
              : context.appBorder,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          modeButton(
            label: 'Stopwatch',
            selected: !isPomo,
            onTap: () => pomoNotifier.setModeEnabled(false),
          ),
          modeButton(
            label: 'Pomodoro',
            selected: isPomo,
            onTap: () => pomoNotifier.setModeEnabled(true),
          ),
        ],
      ),
    );

    final wrappedSwitcher = locked
        ? Tooltip(
            message: 'Stop current session to change mode',
            child: switcher,
          )
        : switcher;

    if (!isPomo) return wrappedSwitcher;

    final scheduleChip = InkWell(
      onTap: locked ? null : () => PomodoroConfigDialog.show(context),
      borderRadius: BorderRadius.circular(18),
      child: Container(
        key: const ValueKey('pomodoro-schedule-chip'),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: locked
              ? context.appSurface.withValues(alpha: 0.7)
              : context.appSurface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: locked
                ? context.appBorder.withValues(alpha: 0.7)
                : context.appBorder,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.tune_rounded,
              size: 14,
              color: locked
                  ? context.appTextMuted.withValues(alpha: 0.7)
                  : context.appPrimary,
            ),
            const SizedBox(width: 5),
            Text(
              scheduleLabel,
              style: TextStyle(
                color: locked
                    ? context.appTextMuted.withValues(alpha: 0.7)
                    : context.appTextPrimary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );

    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          wrappedSwitcher,
          const SizedBox(width: 8),
          locked
              ? Tooltip(
                  message: 'Stop current session to change mode',
                  child: scheduleChip,
                )
              : scheduleChip,
        ],
      ),
    );
  }

  Widget _buildPomodoroStatusSlot({
    required BuildContext context,
    required PomodoroPhase phase,
    required int currentCycle,
    required int cyclesBeforeLongBreak,
    required bool isPaused,
    required bool awaitingNextPhase,
    required Color subjectColor,
  }) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final restAccent =
        isLight ? const Color(0xFF9A6700) : AppColors.resting;
    final totalCycles = cyclesBeforeLongBreak;
    final isBreakPhase =
        phase == PomodoroPhase.shortBreak || phase == PomodoroPhase.longBreak;

    final String label;
    final Color accent;
    if (phase == PomodoroPhase.idle) {
      label = 'Focus · 1 / $totalCycles';
      accent = subjectColor;
    } else if (awaitingNextPhase) {
      if (isBreakPhase) {
        label = phase == PomodoroPhase.longBreak
            ? 'Long Break Ready'
            : 'Break Ready';
        accent = restAccent;
      } else {
        label = 'Focus Ready · $currentCycle / $totalCycles';
        accent = subjectColor;
      }
    } else if (phase == PomodoroPhase.focus) {
      label = isPaused
          ? 'Focus Paused · $currentCycle / $totalCycles'
          : 'Focus · $currentCycle / $totalCycles';
      accent = isPaused ? restAccent : subjectColor;
    } else if (phase == PomodoroPhase.longBreak) {
      label = isPaused ? 'Long Break Paused' : 'Long Break';
      accent = restAccent;
    } else {
      label = isPaused
          ? 'Break Paused · $currentCycle / $totalCycles'
          : 'Short Break · $currentCycle / $totalCycles';
      accent = restAccent;
    }

    final filledDots = phase == PomodoroPhase.idle
        ? 0
        : (phase == PomodoroPhase.longBreak
            ? totalCycles
            : currentCycle.clamp(1, totalCycles).toInt());

    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          label,
          key: const ValueKey('pomodoro-phase-label'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: accent,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 5),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < totalCycles; i++) ...[
              if (i > 0) const SizedBox(width: 4),
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i < filledDots
                      ? accent
                      : context.appBorder.withValues(alpha: 0.7),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _buildPomodoroActions({
    required BuildContext context,
    required PomodoroPhase phase,
    required bool isPaused,
    required bool awaitingNextPhase,
    required PomodoroNotifier pomoNotifier,
    required SubjectModel? currentSubject,
    required Color currentSubjectColor,
  }) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final restBg = isLight ? const Color(0xFFFFBE44) : AppColors.resting;
    final stopBg = AppColors.error;
    final compactPadding =
        const EdgeInsets.symmetric(horizontal: 18, vertical: 14);
    final isBreakPhase =
        phase == PomodoroPhase.shortBreak || phase == PomodoroPhase.longBreak;

    if (phase == PomodoroPhase.idle) {
      return ElevatedButton.icon(
        onPressed: currentSubject == null
            ? null
            : () => pomoNotifier.startFocus(),
        style: ElevatedButton.styleFrom(
          backgroundColor: currentSubjectColor,
          disabledBackgroundColor:
              context.appSurfaceLight.withValues(alpha: 0.4),
          disabledForegroundColor: context.appTextMuted,
          padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 16),
          fixedSize: const Size(296, 56),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(30),
          ),
        ),
        icon: Icon(
          Icons.play_arrow_rounded,
          color: currentSubject == null
              ? context.appTextMuted
              : _foregroundFor(currentSubjectColor),
          size: 28,
        ),
        label: Text(
          'START',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: currentSubject == null
                ? context.appTextMuted
                : _foregroundFor(currentSubjectColor),
          ),
        ),
      );
    }

    if (awaitingNextPhase) {
      final awaitingBreak = isBreakPhase;
      final primaryBg = awaitingBreak ? restBg : currentSubjectColor;
      final primaryFg = _foregroundFor(primaryBg);
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ElevatedButton.icon(
            onPressed: () => pomoNotifier.resume(),
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryBg,
              padding: compactPadding,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(30),
              ),
            ),
            icon: Icon(Icons.play_arrow_rounded, color: primaryFg, size: 22),
            label: Text(
              awaitingBreak ? 'START BREAK' : 'START FOCUS',
              style: TextStyle(
                color: primaryFg,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (awaitingBreak) ...[
            const SizedBox(width: 10),
            OutlinedButton.icon(
              onPressed: () => pomoNotifier.skipBreak(),
              style: OutlinedButton.styleFrom(
                foregroundColor: context.appTextPrimary,
                side: BorderSide(color: context.appBorder),
                padding: compactPadding,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(30),
                ),
              ),
              icon: const Icon(Icons.skip_next_rounded, size: 20),
              label: const Text(
                'SKIP',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
          const SizedBox(width: 10),
          ElevatedButton.icon(
            onPressed: () => pomoNotifier.stop(),
            style: ElevatedButton.styleFrom(
              backgroundColor: stopBg,
              padding: compactPadding,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(30),
              ),
            ),
            icon: Icon(
              Icons.stop_rounded,
              color: _foregroundFor(stopBg),
              size: 22,
            ),
            label: Text(
              'STOP',
              style: TextStyle(
                color: _foregroundFor(stopBg),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      );
    }

    final pauseOrResumeBg = isPaused ? currentSubjectColor : restBg;
    final pauseOrResumeFg = _foregroundFor(pauseOrResumeBg);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ElevatedButton.icon(
          onPressed: isPaused
              ? () => pomoNotifier.resume()
              : () => pomoNotifier.pause(),
          style: ElevatedButton.styleFrom(
            backgroundColor: pauseOrResumeBg,
            padding: compactPadding,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(30),
            ),
          ),
          icon: Icon(
            isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
            color: pauseOrResumeFg,
            size: 22,
          ),
          label: Text(
            isPaused ? 'RESUME' : 'PAUSE',
            style: TextStyle(
              color: pauseOrResumeFg,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        if (isBreakPhase) ...[
          const SizedBox(width: 10),
          OutlinedButton.icon(
            onPressed: () => pomoNotifier.skipBreak(),
            style: OutlinedButton.styleFrom(
              foregroundColor: context.appTextPrimary,
              side: BorderSide(color: context.appBorder),
              padding: compactPadding,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(30),
              ),
            ),
            icon: const Icon(Icons.skip_next_rounded, size: 20),
            label: const Text(
              'SKIP BREAK',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
        const SizedBox(width: 10),
        ElevatedButton.icon(
          onPressed: () => pomoNotifier.stop(),
          style: ElevatedButton.styleFrom(
            backgroundColor: stopBg,
            padding: compactPadding,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(30),
            ),
          ),
          icon: Icon(
            Icons.stop_rounded,
            color: _foregroundFor(stopBg),
            size: 22,
          ),
          label: Text(
            'STOP',
            style: TextStyle(
              color: _foregroundFor(stopBg),
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen<String?>(
      timerNotifierProvider.select((s) => s.lastError),
      (prev, next) {
        if (next != null && next.isNotEmpty && next != prev) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(next),
              backgroundColor: AppColors.error,
            ),
          );
          ref.read(timerNotifierProvider.notifier).clearLastError();
        }
      },
    );
    final isRunning =
        ref.watch(timerNotifierProvider.select((s) => s.isRunning));
    final isPaused =
        ref.watch(timerNotifierProvider.select((s) => s.isPaused));
    final currentSubject =
        ref.watch(timerNotifierProvider.select((s) => s.currentSubject));
    final subjects =
        ref.watch(timerNotifierProvider.select((s) => s.subjects));
    final showRestTime =
        ref.watch(settingsNotifierProvider.select((s) => s.showRestTime));
    final pomoUi = ref.watch(
      pomodoroNotifierProvider.select(
        (s) => (
          enabled: s.config.enabled,
          focusMinutes: s.config.focusMinutes,
          shortBreakMinutes: s.config.shortBreakMinutes,
          longBreakMinutes: s.config.longBreakMinutes,
          cyclesBeforeLongBreak: s.config.cyclesBeforeLongBreak,
          phase: s.phase,
          currentCycle: s.currentCycle,
          isPaused: s.isPaused,
          awaitingNextPhase: s.awaitingNextPhase,
          isAlarmRinging: s.isAlarmRinging,
        ),
      ),
    );
    final pomoNotifier = ref.read(pomodoroNotifierProvider.notifier);
    final isPomodoroMode = pomoUi.enabled;
    final modeLocked =
        isRunning || isPaused || pomoUi.phase != PomodoroPhase.idle;
    final isCompact = MediaQuery.sizeOf(context).height < 560;
    final notifier = ref.read(timerNotifierProvider.notifier);
    final t = ref.watch(appTranslationProvider);
    final palette = context.palette;

    final currentSubjectColor = currentSubject?.color ?? palette.primary;

    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        child: Column(
          children: [
            // Top Header - Study Time, Mode Switcher & Subject Selector
            //
            // The bar is full width on purpose: a Container without a width in a
            // centred Column shrinks to its content and gets centred, so a longer
            // subject name used to shift the whole bar sideways. The subject chip
            // is bounded below for the same reason.
            SizedBox(
              width: double.infinity,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final wideHeader = constraints.maxWidth >= 660;
                  final totalTimeWidget = Column(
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
                              timerNotifierProvider
                                  .select((s) => s.todayTotalMs ~/ 1000),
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
                  );
                  final subjectSelectorWidget = InkWell(
                    onTap: () {
                      final liveState = ref.read(timerNotifierProvider);
                      final activeElapsed = liveState.sessionElapsedMs -
                          liveState.lastSyncedSessionElapsedMs;
                      SubjectManagementDialog.show(
                        context,
                        subjects: subjects,
                        selectedSubject: currentSubject,
                        activeSubjectId:
                            (liveState.isRunning || liveState.isPaused)
                                ? liveState.currentSubject?.id
                                : null,
                        activeElapsedMs: activeElapsed > 0 ? activeElapsed : 0,
                        onSelectSubject: (subject) =>
                            notifier.selectSubject(subject),
                        onCreateSubject: (title, colorInt) =>
                            notifier.createSubject(title, colorInt),
                        onUpdateSubject: (subject) =>
                            notifier.updateSubject(subject),
                        onArchiveSubject: (id, archive) =>
                            notifier.archiveSubject(id, archive),
                        onDeleteSubject: (id) => notifier.deleteSubject(id),
                      );
                    },
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        color: currentSubjectColor.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(20),
                        border:
                            Border.all(color: currentSubjectColor, width: 1.5),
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
                            constraints: const BoxConstraints(maxWidth: 220),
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
                  );
                  final modeSwitcherWidget = _buildModeSwitcher(
                    context: context,
                    isPomodoroEnabled: pomoUi.enabled,
                    focusMinutes: pomoUi.focusMinutes,
                    shortBreakMinutes: pomoUi.shortBreakMinutes,
                    cyclesBeforeLongBreak: pomoUi.cyclesBeforeLongBreak,
                    pomoNotifier: pomoNotifier,
                    locked: modeLocked,
                  );

                  return Container(
                    key: TimerScreen.headerKey,
                    color: palette.surface,
                    padding: EdgeInsets.symmetric(
                      horizontal: wideHeader ? 20 : 14,
                      vertical: wideHeader ? 12 : 8,
                    ),
                    child: wideHeader
                        ? Row(
                            children: [
                              Expanded(
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: SingleChildScrollView(
                                    scrollDirection: Axis.horizontal,
                                    child: totalTimeWidget,
                                  ),
                                ),
                              ),
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 8),
                                child: modeSwitcherWidget,
                              ),
                              Expanded(
                                child: Align(
                                  alignment: Alignment.centerRight,
                                  child: SingleChildScrollView(
                                    scrollDirection: Axis.horizontal,
                                    reverse: true,
                                    child: subjectSelectorWidget,
                                  ),
                                ),
                              ),
                            ],
                          )
                        : Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: SingleChildScrollView(
                                      scrollDirection: Axis.horizontal,
                                      child: totalTimeWidget,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: SingleChildScrollView(
                                      scrollDirection: Axis.horizontal,
                                      reverse: true,
                                      child: subjectSelectorWidget,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: modeSwitcherWidget,
                              ),
                            ],
                          ),
                  );
                },
              ),
            ),

            // Offline / Pending Sync Banner
            Consumer(
              builder: (context, ref, _) {
                final syncState = ref.watch(offlineSyncNotifierProvider);
                if (!syncState.hasPending) return const SizedBox.shrink();
                final connState = ref.watch(connectionControllerProvider);
                final isExpired = connState.isSessionExpired;
                final isOffline = connState.isOffline;
                final attentionItem = syncState.firstAttentionSession;
                final hasAttention = syncState.hasNeedsAttention;
                final useErrorTone = isExpired || hasAttention;
                final isLight =
                    Theme.of(context).brightness == Brightness.light;
                final accent = useErrorTone
                    ? (isLight ? const Color(0xFFB3263E) : AppColors.error)
                    : (isLight ? const Color(0xFF9A6700) : AppColors.warning);
                final word = syncState.pendingCount == 1 ? 'session' : 'sessions';

                final String headline;
                if (isExpired) {
                  headline =
                      'Session expired — sign in again to sync ${syncState.pendingCount} saved $word';
                } else if (isOffline) {
                  headline =
                      'Offline — ${syncState.pendingCount} $word saved locally (will sync automatically when back online)';
                } else if (hasAttention) {
                  headline =
                      '${syncState.needsAttentionCount} $word could not be synced';
                } else {
                  headline = '${syncState.pendingCount} $word pending sync';
                }

                String? detailText;
                if (!isExpired && !isOffline && attentionItem != null) {
                  final code = attentionItem.errorCode;
                  final msg = attentionItem.lastError ?? 'Server rejected session.';
                  detailText = (code != null &&
                          code.isNotEmpty &&
                          !msg.contains(code))
                      ? '$msg ($code)'
                      : msg;
                }

                return Container(
                  margin: const EdgeInsets.fromLTRB(24, 12, 24, 0),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: accent),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Icon(
                            isExpired
                                ? Icons.lock_clock_outlined
                                : hasAttention
                                    ? Icons.error_outline_rounded
                                    : Icons.cloud_off,
                            color: accent,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              headline,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: context.appTextPrimary,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          if (isOffline)
                            TextButton(
                              onPressed: connState.isProbing
                                  ? null
                                  : () => ref
                                      .read(connectionControllerProvider.notifier)
                                      .probeNow(),
                              style: TextButton.styleFrom(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 8),
                                minimumSize: const Size(0, 32),
                              ),
                              child: connState.isProbing
                                  ? SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: accent,
                                      ),
                                    )
                                  : Text(
                                      'Retry',
                                      style: TextStyle(
                                        color: accent,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    ),
                            )
                          else if (!isExpired)
                            Wrap(
                              spacing: 4,
                              children: [
                                if (hasAttention)
                                  TextButton(
                                    onPressed: syncState.isSyncing
                                        ? null
                                        : () => ref
                                            .read(offlineSyncNotifierProvider
                                                .notifier)
                                            .discardAllNeedsAttention(),
                                    style: TextButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8),
                                      minimumSize: const Size(0, 32),
                                    ),
                                    child: Text(
                                      'Discard',
                                      style: TextStyle(
                                        color: context.appTextSecondary,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                TextButton(
                                  onPressed: syncState.isSyncing
                                      ? null
                                      : () async {
                                          final res = await ref
                                              .read(offlineSyncNotifierProvider
                                                  .notifier)
                                              .syncNow(
                                                includeNeedsAttention: true,
                                              );
                                          if (!context.mounted) return;
                                          final message = ref
                                                  .read(
                                                      offlineSyncNotifierProvider)
                                                  .lastSyncMessage ??
                                              (res.remaining == 0
                                                  ? t.tr('synchronized',
                                                      fallback: 'Synchronized!')
                                                  : '${res.totalSynced} sent, ${res.remaining} pending.');
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                            SnackBar(
                                              content: Text(message),
                                              backgroundColor:
                                                  res.remaining == 0
                                                      ? AppColors.success
                                                      : useErrorTone ||
                                                              res.totalFailed >
                                                                  0
                                                          ? AppColors.error
                                                          : AppColors.warning,
                                            ),
                                          );
                                        },
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8),
                                    minimumSize: const Size(0, 32),
                                  ),
                                  child: syncState.isSyncing
                                      ? SizedBox(
                                          width: 14,
                                          height: 14,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: accent,
                                          ),
                                        )
                                      : Text(
                                          hasAttention
                                              ? 'Retry'
                                              : t.tr('refresh_sync',
                                                  fallback: 'Sync'),
                                          style: TextStyle(
                                            color: accent,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 12,
                                          ),
                                        ),
                                ),
                              ],
                            ),
                        ],
                      ),
                      if (detailText != null)
                        Padding(
                          padding: const EdgeInsets.only(left: 26, top: 2),
                          child: Text(
                            detailText,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: context.appTextSecondary,
                              fontSize: 11,
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),

            // Center Timer Area
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: isPomodoroMode
                                ? Consumer(
                                    builder: (context, ref, _) {
                                      final remainingMs = ref.watch(
                                        pomodoroNotifierProvider
                                            .select((s) => s.remainingMs),
                                      );
                                      return TimerDisplay(
                                        elapsedMs: remainingMs,
                                        fontSize: 64,
                                      );
                                    },
                                  )
                                : Consumer(
                                    builder: (context, ref, _) {
                                      final elapsedMs = ref.watch(
                                        timerNotifierProvider.select(
                                          (s) => s.isPaused
                                              ? (showRestTime
                                                  ? s.sessionRestMs
                                                  : s.sessionElapsedMs)
                                              : s.sessionElapsedMs,
                                        ),
                                      );
                                      return TimerDisplay(
                                        elapsedMs: elapsedMs,
                                        fontSize: 64,
                                      );
                                    },
                                  ),
                          ),
                          if (isPomodoroMode) ...[
                            const SizedBox(height: 6),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 260),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(2),
                                child: Consumer(
                                  builder: (context, ref, _) {
                                    final progress = ref.watch(
                                      pomodoroNotifierProvider.select(
                                        (s) => (
                                          remainingMs: s.remainingMs,
                                          phaseTotalMs: s.phaseTotalMs,
                                          isBreakPhase: s.isBreakPhase,
                                        ),
                                      ),
                                    );
                                    return LinearProgressIndicator(
                                      value: progress.phaseTotalMs > 0
                                          ? ((progress.phaseTotalMs -
                                                      progress.remainingMs) /
                                                  progress.phaseTotalMs)
                                              .clamp(0.0, 1.0)
                                          : 0.0,
                                      minHeight: 4,
                                      backgroundColor: context.appBorder
                                          .withValues(alpha: 0.5),
                                      color: progress.isBreakPhase
                                          ? (Theme.of(context).brightness ==
                                                  Brightness.light
                                              ? const Color(0xFF9A6700)
                                              : AppColors.resting)
                                          : currentSubjectColor,
                                    );
                                  },
                                ),
                              ),
                            ),
                          ],
                          // Fixed-height slot: the paused chip and the subject
                          // name have different heights, and without a reserved
                          // box the digits moved up or down when pausing.
                          SizedBox(
                            height: isCompact ? 38 : 44,
                            child: Center(
                              child: isPomodoroMode
                                  ? _buildPomodoroStatusSlot(
                                      context: context,
                                      phase: pomoUi.phase,
                                      currentCycle: pomoUi.currentCycle,
                                      cyclesBeforeLongBreak:
                                          pomoUi.cyclesBeforeLongBreak,
                                      isPaused: pomoUi.isPaused,
                                      awaitingNextPhase:
                                          pomoUi.awaitingNextPhase,
                                      subjectColor: currentSubjectColor,
                                    )
                                  : isPaused && showRestTime
                                      ? Container(
                                          key: const ValueKey(
                                              'timer-resting-badge'),
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 16, vertical: 6),
                                          decoration: BoxDecoration(
                                            color: AppColors.resting
                                                .withValues(alpha: 0.18),
                                            borderRadius:
                                                BorderRadius.circular(16),
                                            border: Border.all(
                                                color: AppColors.resting
                                                    .withValues(alpha: 0.4)),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const Icon(Icons.coffee_rounded,
                                                  color: AppColors.resting,
                                                  size: 16),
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
                                      : !isPaused && currentSubject != null
                                          // Bounded so a long name cannot push the
                                          // timer block wider than the window.
                                          ? ConstrainedBox(
                                              constraints: const BoxConstraints(
                                                  maxWidth: 320),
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
                          if (isPomodoroMode && pomoUi.isAlarmRinging) ...[
                            const SizedBox(height: 6),
                            Builder(builder: (context) {
                              final isLight = Theme.of(context).brightness ==
                                  Brightness.light;
                              final alarmAccent = isLight
                                  ? const Color(0xFFB3263E)
                                  : AppColors.error;
                              return InkWell(
                                key: const ValueKey('pomodoro-dismiss-alarm'),
                                onTap: () => pomoNotifier.dismissAlarm(),
                                borderRadius: BorderRadius.circular(16),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: alarmAccent.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(color: alarmAccent),
                                  ),
                                  child: Text(
                                    '🔔 Alarm ringing · Dismiss',
                                    style: TextStyle(
                                      color: context.appTextPrimary,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ],
                        ],
                      ),
                      // Keep the action reachable when the title bar leaves only
                      // 448 logical pixels: 36 px would overflow by exactly 28 px.
                      SizedBox(height: isCompact ? 8 : 28),

                      // Timer Action Buttons
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: isPomodoroMode
                              ? _buildPomodoroActions(
                                  context: context,
                                  phase: pomoUi.phase,
                                  isPaused: pomoUi.isPaused,
                                  awaitingNextPhase: pomoUi.awaitingNextPhase,
                                  pomoNotifier: pomoNotifier,
                                  currentSubject: currentSubject,
                                  currentSubjectColor: currentSubjectColor,
                                )
                              : Row(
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
                                          disabledForegroundColor:
                                              context.appTextMuted,
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 40, vertical: 16),
                                          fixedSize: const Size(296, 56),
                                          shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(30)),
                                        ),
                                        icon: Icon(
                                          Icons.play_arrow_rounded,
                                          color: currentSubject == null
                                              ? context.appTextMuted
                                              : _foregroundFor(
                                                  currentSubjectColor),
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
                                                : _foregroundFor(
                                                    currentSubjectColor),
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
                                              borderRadius:
                                                  BorderRadius.circular(30)),
                                        ),
                                        icon: Icon(Icons.pause_rounded,
                                            color: _foregroundFor(
                                                AppColors.resting),
                                            size: 24),
                                        label: Text(
                                            t
                                                .tr('pause', fallback: 'PAUSE')
                                                .toUpperCase(),
                                            style: TextStyle(
                                                color: _foregroundFor(
                                                    AppColors.resting),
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
                                              borderRadius:
                                                  BorderRadius.circular(30)),
                                        ),
                                        icon: Icon(Icons.stop_rounded,
                                            color:
                                                _foregroundFor(AppColors.error),
                                            size: 24),
                                        label: Text(
                                            t
                                                .tr('stop', fallback: 'STOP')
                                                .toUpperCase(),
                                            style: TextStyle(
                                                color: _foregroundFor(
                                                    AppColors.error),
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
                                              borderRadius:
                                                  BorderRadius.circular(30)),
                                        ),
                                        icon: Icon(Icons.play_arrow_rounded,
                                            color: _foregroundFor(
                                                currentSubjectColor),
                                            size: 24),
                                        label: Text(
                                            t
                                                .tr('restart',
                                                    fallback: 'RESUME')
                                                .toUpperCase(),
                                            style: TextStyle(
                                                color: _foregroundFor(
                                                    currentSubjectColor),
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
                                              borderRadius:
                                                  BorderRadius.circular(30)),
                                        ),
                                        icon: Icon(Icons.stop_rounded,
                                            color:
                                                _foregroundFor(AppColors.error),
                                            size: 24),
                                        label: Text(
                                            t
                                                .tr('stop', fallback: 'STOP')
                                                .toUpperCase(),
                                            style: TextStyle(
                                                color: _foregroundFor(
                                                    AppColors.error),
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
            ),
          ],
        ),
      ),
    );
  }
}
