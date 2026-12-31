import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/services/windows_alert_service.dart';
import '../auth/auth_notifier.dart';
import '../settings/settings_notifier.dart';
import '../timer/timer_notifier.dart';
import 'pomodoro_models.dart';

class PomodoroNotifier extends StateNotifier<PomodoroState> {
  final Future<void> Function() _startStudy;
  final Future<void> Function() _pauseStudy;
  final Future<void> Function() _stopStudy;
  final bool Function() _hasSubject;
  final bool Function() _isTimerRunning;
  final bool Function() _isTimerPaused;
  final WindowsAlertService _alertService;
  final String Function() _soundSettingReader;
  final int Function() _repeatCountReader;
  final SharedPreferences? _prefs;
  final DateTime Function() _now;

  Timer? _ticker;
  Timer? _backgroundExpiryTimer;
  bool _isBackgrounded = false;
  bool _configTouched = false;
  bool _isOrchestrating = false;
  bool _isCompleting = false;

  PomodoroNotifier({
    required Future<void> Function() startStudy,
    required Future<void> Function() pauseStudy,
    required Future<void> Function() stopStudy,
    required bool Function() hasSubject,
    required bool Function() isTimerRunning,
    required bool Function() isTimerPaused,
    required WindowsAlertService alertService,
    required String Function() soundSettingReader,
    required int Function() repeatCountReader,
    SharedPreferences? prefs,
    DateTime Function()? now,
  })  : _startStudy = startStudy,
        _pauseStudy = pauseStudy,
        _stopStudy = stopStudy,
        _hasSubject = hasSubject,
        _isTimerRunning = isTimerRunning,
        _isTimerPaused = isTimerPaused,
        _alertService = alertService,
        _soundSettingReader = soundSettingReader,
        _repeatCountReader = repeatCountReader,
        _prefs = prefs,
        _now = now ?? DateTime.now,
        super(PomodoroState.initial(config: _loadInitialConfig(prefs))) {
    if (_prefs == null) {
      _loadConfigAsync();
    }
  }

  static PomodoroConfig _loadInitialConfig(SharedPreferences? prefs) {
    if (prefs == null) return const PomodoroConfig();
    try {
      return PomodoroConfig.tryParse(prefs.getString(PomodoroConfig.storageKey)) ??
          const PomodoroConfig();
    } catch (_) {
      return const PomodoroConfig();
    }
  }

  Future<void> _loadConfigAsync() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved =
          PomodoroConfig.tryParse(prefs.getString(PomodoroConfig.storageKey));
      if (!mounted || _configTouched || saved == null) return;
      final focusMs = saved.focusMinutes * 60000;
      state = state.phase == PomodoroPhase.idle
          ? state.copyWith(
              config: saved,
              remainingMs: focusMs,
              phaseTotalMs: focusMs,
            )
          : state.copyWith(config: saved);
    } catch (_) {}
  }

  Future<void> _saveConfig(PomodoroConfig config) async {
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      await prefs.setString(PomodoroConfig.storageKey, config.toJsonString());
    } catch (_) {}
  }

  void _startTicker() {
    _cancelTicker();
    if (!mounted || !state.isCountingDown) return;
    if (_isBackgrounded) {
      final endsAt = state.phaseEndsAt;
      if (endsAt == null) return;
      final remaining = endsAt.difference(_now());
      final delay = remaining <= Duration.zero
          ? Duration.zero
          : remaining + const Duration(milliseconds: 50);
      _backgroundExpiryTimer = Timer(delay, () {
        _backgroundExpiryTimer = null;
        syncClock();
      });
      return;
    }
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      syncClock();
    });
  }

  void _cancelTicker() {
    _ticker?.cancel();
    _ticker = null;
    _backgroundExpiryTimer?.cancel();
    _backgroundExpiryTimer = null;
  }

  /// Switches between the 1s foreground ticker and a single one-shot expiry
  /// timer while the window is minimized/hidden so background ticks drop to 0.
  void setBackgrounded(bool isBackgrounded) {
    if (_isBackgrounded == isBackgrounded) return;
    _isBackgrounded = isBackgrounded;
    if (_isBackgrounded) {
      if (state.isCountingDown) {
        _startTicker();
      } else {
        _cancelTicker();
      }
      return;
    }
    _cancelTicker();
    if (state.isCountingDown) {
      unawaited(syncClock());
      if (mounted && !_isCompleting && state.isCountingDown) {
        _startTicker();
      }
    }
  }

  int _computeRemainingMs() {
    final endsAt = state.phaseEndsAt;
    if (endsAt == null) return math.max<int>(0, state.remainingMs);
    return math.max<int>(0, endsAt.difference(_now()).inMilliseconds);
  }

  Future<void> _stopAlerts() async {
    await _alertService.stopAlarm();
    await _alertService.stopFlash();
  }

  Future<void> _triggerCompletionAlert() => _triggerPhaseAlert();

  Future<void> _completeRoutine({required bool withAlert}) async {
    _cancelTicker();
    if (withAlert) {
      await _triggerCompletionAlert();
    } else {
      await _stopAlerts();
    }
    if (!mounted) return;

    final keepAlarmRinging = withAlert && state.isAlarmRinging;
    _resetToIdleLocal(keepAlarmRinging: keepAlarmRinging);

    _isOrchestrating = true;
    try {
      await _stopStudy();
    } finally {
      _isOrchestrating = false;
    }
  }

  Future<void> _triggerPhaseAlert() async {
    await _alertService.flashTaskbar();
    final sound = _soundSettingReader();
    final repeat = _repeatCountReader().clamp(1, 5).toInt();
    if (sound == 'mute') {
      if (mounted) state = state.copyWith(isAlarmRinging: false);
      return;
    }
    if (mounted) state = state.copyWith(isAlarmRinging: true);
    await _alertService.playAlarm(
      soundSetting: sound,
      repeatCount: repeat,
      onFinished: () {
        if (mounted) state = state.copyWith(isAlarmRinging: false);
      },
    );
  }

  Future<bool> setModeEnabled(bool enabled) async {
    if (state.phase != PomodoroPhase.idle ||
        _isTimerRunning() ||
        _isTimerPaused()) {
      return false;
    }
    final next = state.config.copyWith(enabled: enabled).normalized();
    _configTouched = true;
    final focusMs = next.focusMinutes * 60000;
    state = state.copyWith(
      config: next,
      remainingMs: focusMs,
      phaseTotalMs: focusMs,
    );
    await _saveConfig(next);
    return true;
  }

  Future<void> updateConfig(PomodoroConfig next) async {
    final normalized = next.normalized();
    _configTouched = true;
    if (state.phase == PomodoroPhase.idle) {
      final focusMs = normalized.focusMinutes * 60000;
      state = state.copyWith(
        config: normalized,
        remainingMs: focusMs,
        phaseTotalMs: focusMs,
      );
    } else {
      state = state.copyWith(config: normalized);
    }
    await _saveConfig(normalized);
  }

  Future<bool> startFocus() async {
    if (!_hasSubject()) return false;
    await _stopAlerts();
    if (!mounted) return false;

    final wasAwaitingFocus =
        state.phase == PomodoroPhase.focus && state.awaitingNextPhase;
    final targetCycle = wasAwaitingFocus ? state.currentCycle : 1;
    final targetCompleted =
        wasAwaitingFocus ? state.completedFocusCount : 0;

    _isOrchestrating = true;
    try {
      await _startStudy();
    } finally {
      _isOrchestrating = false;
    }
    if (!mounted) return false;
    if (!_isTimerRunning()) {
      _resetToIdleLocal();
      return false;
    }

    final focusMs = state.config.focusMinutes * 60000;
    state = state.copyWith(
      phase: PomodoroPhase.focus,
      currentCycle: targetCycle,
      completedFocusCount: targetCompleted,
      phaseTotalMs: focusMs,
      remainingMs: focusMs,
      phaseEndsAt: _now().add(Duration(milliseconds: focusMs)),
      isPaused: false,
      awaitingNextPhase: false,
      isAlarmRinging: false,
    );
    _startTicker();
    return true;
  }

  Future<void> pause() async {
    if (state.phase == PomodoroPhase.idle ||
        state.isPaused ||
        state.awaitingNextPhase) {
      return;
    }
    final remaining = _computeRemainingMs();
    _cancelTicker();
    await _stopAlerts();
    if (!mounted) return;

    state = state.copyWith(
      isPaused: true,
      remainingMs: remaining,
      clearPhaseEndsAt: true,
      isAlarmRinging: false,
    );

    if (state.phase == PomodoroPhase.focus) {
      _isOrchestrating = true;
      try {
        await _pauseStudy();
      } finally {
        _isOrchestrating = false;
      }
    }
  }

  Future<void> resume() async {
    if (state.phase == PomodoroPhase.idle) return;
    await _stopAlerts();
    if (!mounted) return;

    if (state.awaitingNextPhase) {
      if (state.phase == PomodoroPhase.focus) {
        await startFocus();
        return;
      }
      final breakMs = math.max<int>(1000, state.remainingMs);
      state = state.copyWith(
        isPaused: false,
        awaitingNextPhase: false,
        isAlarmRinging: false,
        phaseEndsAt: _now().add(Duration(milliseconds: breakMs)),
      );
      _startTicker();
      return;
    }

    if (!state.isPaused) return;
    if (state.phase == PomodoroPhase.focus) {
      _isOrchestrating = true;
      try {
        await _startStudy();
      } finally {
        _isOrchestrating = false;
      }
      if (!mounted) return;
      if (!_isTimerRunning()) {
        _resetToIdleLocal();
        return;
      }
    }

    final remaining = math.max<int>(1000, state.remainingMs);
    state = state.copyWith(
      isPaused: false,
      isAlarmRinging: false,
      phaseEndsAt: _now().add(Duration(milliseconds: remaining)),
    );
    _startTicker();
  }

  Future<void> skipBreak() async {
    if (!state.isBreakPhase) return;
    if (state.phase == PomodoroPhase.longBreak) {
      await _completeRoutine(withAlert: false);
      return;
    }
    _cancelTicker();
    await _stopAlerts();
    if (!mounted) return;

    final int nextCycle = _nextCycleAfter(state.phase);
    final int focusMs = state.config.focusMinutes * 60000;

    if (_hasSubject()) {
      _isOrchestrating = true;
      try {
        await _startStudy();
      } finally {
        _isOrchestrating = false;
      }
      if (!mounted) return;
      if (!_isTimerRunning()) {
        _resetToIdleLocal();
        return;
      }
      state = state.copyWith(
        phase: PomodoroPhase.focus,
        currentCycle: nextCycle,
        phaseTotalMs: focusMs,
        remainingMs: focusMs,
        phaseEndsAt: _now().add(Duration(milliseconds: focusMs)),
        isPaused: false,
        awaitingNextPhase: false,
        isAlarmRinging: false,
      );
      _startTicker();
    } else {
      state = state.copyWith(
        phase: PomodoroPhase.focus,
        currentCycle: nextCycle,
        phaseTotalMs: focusMs,
        remainingMs: focusMs,
        clearPhaseEndsAt: true,
        isPaused: false,
        awaitingNextPhase: true,
        isAlarmRinging: false,
      );
    }
  }

  Future<void> stop() async {
    _cancelTicker();
    await _stopAlerts();
    if (!mounted) return;

    _resetToIdleLocal();

    if (_isTimerRunning() || _isTimerPaused()) {
      _isOrchestrating = true;
      try {
        await _stopStudy();
      } finally {
        _isOrchestrating = false;
      }
    }
  }

  Future<void> dismissAlarm() async {
    await _stopAlerts();
    if (!mounted) return;
    if (state.isAlarmRinging) {
      state = state.copyWith(isAlarmRinging: false);
    }
  }

  Future<void> resetOnAccountChange() async {
    _cancelTicker();
    await _stopAlerts();
    if (!mounted) return;
    _resetToIdleLocal();
  }

  void _resetToIdleLocal({bool keepAlarmRinging = false}) {
    final focusMs = state.config.focusMinutes * 60000;
    state = state.copyWith(
      phase: PomodoroPhase.idle,
      currentCycle: 1,
      completedFocusCount: 0,
      clearPhaseEndsAt: true,
      remainingMs: focusMs,
      phaseTotalMs: focusMs,
      isPaused: false,
      awaitingNextPhase: false,
      isAlarmRinging: keepAlarmRinging,
    );
  }

  int _nextCycleAfter(PomodoroPhase finishedPhase) {
    if (finishedPhase == PomodoroPhase.longBreak) return 1;
    if (state.currentCycle >= state.config.cyclesBeforeLongBreak) return 1;
    return state.currentCycle + 1;
  }

  /// Syncs the active countdown against the wall clock (`phaseEndsAt`).
  /// After sleep or minimization, advances **at most one** phase and fires
  /// **at most one** alarm.
  Future<void> syncClock() async {
    if (!mounted || _isCompleting || !state.isCountingDown) return;
    final endsAt = state.phaseEndsAt;
    if (endsAt == null) return;
    final remaining = endsAt.difference(_now()).inMilliseconds;
    if (remaining <= 0) {
      await _completeCurrentPhase();
    } else {
      state = state.copyWith(remainingMs: remaining);
    }
  }

  Future<void> _completeCurrentPhase() async {
    if (_isCompleting || !state.isCountingDown) return;
    _isCompleting = true;
    _cancelTicker();
    try {
      final completedPhase = state.phase;
      if (completedPhase == PomodoroPhase.focus) {
        final isFinalCycle =
            state.currentCycle >= state.config.cyclesBeforeLongBreak;
        if (isFinalCycle && state.config.longBreakMinutes == 0) {
          await _completeRoutine(withAlert: true);
          return;
        }

        await _triggerPhaseAlert();
        if (!mounted) return;

        final nextCompleted = state.completedFocusCount + 1;
        final useLongBreak = state.config.longBreakMinutes > 0 && isFinalCycle;
        final nextBreak =
            useLongBreak ? PomodoroPhase.longBreak : PomodoroPhase.shortBreak;
        final breakMs = (useLongBreak
                ? state.config.longBreakMinutes
                : state.config.shortBreakMinutes) *
            60000;

        _isOrchestrating = true;
        try {
          await _pauseStudy();
        } finally {
          _isOrchestrating = false;
        }
        if (!mounted) return;

        if (state.config.autoStartBreak) {
          state = state.copyWith(
            phase: nextBreak,
            completedFocusCount: nextCompleted,
            phaseTotalMs: breakMs,
            remainingMs: breakMs,
            phaseEndsAt: _now().add(Duration(milliseconds: breakMs)),
            isPaused: false,
            awaitingNextPhase: false,
          );
          _startTicker();
        } else {
          state = state.copyWith(
            phase: nextBreak,
            completedFocusCount: nextCompleted,
            phaseTotalMs: breakMs,
            remainingMs: breakMs,
            clearPhaseEndsAt: true,
            isPaused: false,
            awaitingNextPhase: true,
          );
        }
      } else if (completedPhase == PomodoroPhase.longBreak) {
        await _completeRoutine(withAlert: true);
        return;
      } else if (completedPhase == PomodoroPhase.shortBreak) {
        await _triggerPhaseAlert();
        if (!mounted) return;

        final nextCycle = _nextCycleAfter(completedPhase);
        final focusMs = state.config.focusMinutes * 60000;

        if (state.config.autoStartFocus && _hasSubject()) {
          _isOrchestrating = true;
          try {
            await _startStudy();
          } finally {
            _isOrchestrating = false;
          }
          if (!mounted) return;
          if (_isTimerRunning()) {
            state = state.copyWith(
              phase: PomodoroPhase.focus,
              currentCycle: nextCycle,
              phaseTotalMs: focusMs,
              remainingMs: focusMs,
              phaseEndsAt: _now().add(Duration(milliseconds: focusMs)),
              isPaused: false,
              awaitingNextPhase: false,
            );
            _startTicker();
            return;
          }
        }

        state = state.copyWith(
          phase: PomodoroPhase.focus,
          currentCycle: nextCycle,
          phaseTotalMs: focusMs,
          remainingMs: focusMs,
          clearPhaseEndsAt: true,
          isPaused: false,
          awaitingNextPhase: true,
        );
      }
    } finally {
      _isCompleting = false;
    }
  }

  /// Synchronizes Pomodoro when the user (or YPT mobile remote stop) changes
  /// `TimerNotifier` outside of Pomodoro orchestration.
  void handleTimerStatusChanged({
    required bool prevRunning,
    required bool prevPaused,
    required bool nextRunning,
    required bool nextPaused,
  }) {
    if (_isOrchestrating) return;
    if (state.phase == PomodoroPhase.idle) {
      if (!prevRunning && nextRunning && state.isAlarmRinging) {
        unawaited(_stopAlerts());
        state = state.copyWith(isAlarmRinging: false);
      }
      return;
    }

    // External stop, remote mobile stop, or server-refused _rollbackStart.
    if ((prevRunning || prevPaused) && !nextRunning && !nextPaused) {
      _cancelTicker();
      unawaited(_stopAlerts());
      _resetToIdleLocal();
      return;
    }

    // Manual pause during active Focus countdown.
    if (prevRunning && !nextRunning && nextPaused) {
      if (state.phase == PomodoroPhase.focus &&
          !state.isPaused &&
          !state.awaitingNextPhase) {
        final remaining = _computeRemainingMs();
        _cancelTicker();
        unawaited(_stopAlerts());
        state = state.copyWith(
          isPaused: true,
          remainingMs: remaining,
          clearPhaseEndsAt: true,
          isAlarmRinging: false,
        );
      }
      return;
    }

    // Manual start/resume on TimerScreen.
    if (!prevRunning && nextRunning) {
      unawaited(_stopAlerts());
      if (state.phase == PomodoroPhase.focus &&
          state.isPaused &&
          !state.awaitingNextPhase) {
        final remaining = math.max<int>(1000, state.remainingMs);
        state = state.copyWith(
          isPaused: false,
          isAlarmRinging: false,
          phaseEndsAt: _now().add(Duration(milliseconds: remaining)),
        );
        _startTicker();
      } else {
        final nextCycle = state.isBreakPhase
            ? _nextCycleAfter(state.phase)
            : state.currentCycle;
        final focusMs = state.config.focusMinutes * 60000;
        state = state.copyWith(
          phase: PomodoroPhase.focus,
          currentCycle: nextCycle,
          phaseTotalMs: focusMs,
          remainingMs: focusMs,
          phaseEndsAt: _now().add(Duration(milliseconds: focusMs)),
          isPaused: false,
          awaitingNextPhase: false,
          isAlarmRinging: false,
        );
        _startTicker();
      }
    }
  }

  @override
  void dispose() {
    _cancelTicker();
    unawaited(_stopAlerts());
    super.dispose();
  }
}

final pomodoroNotifierProvider =
    StateNotifierProvider<PomodoroNotifier, PomodoroState>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  final alertService = ref.watch(windowsAlertServiceProvider);

  final notifier = PomodoroNotifier(
    startStudy: () => ref.read(timerNotifierProvider.notifier).startStudy(),
    pauseStudy: () => ref.read(timerNotifierProvider.notifier).pauseStudy(),
    stopStudy: () => ref.read(timerNotifierProvider.notifier).stopStudy(),
    hasSubject: () => ref.read(timerNotifierProvider).currentSubject != null,
    isTimerRunning: () => ref.read(timerNotifierProvider).isRunning,
    isTimerPaused: () => ref.read(timerNotifierProvider).isPaused,
    alertService: alertService,
    soundSettingReader: () => ref.read(settingsNotifierProvider).alarmSound,
    repeatCountReader: () =>
        ref.read(settingsNotifierProvider).alarmRepeatCount,
    prefs: prefs,
  );

  ref.listen<(bool, bool)>(
    timerNotifierProvider.select((s) => (s.isRunning, s.isPaused)),
    (prev, next) {
      final p = prev ?? (false, false);
      notifier.handleTimerStatusChanged(
        prevRunning: p.$1,
        prevPaused: p.$2,
        nextRunning: next.$1,
        nextPaused: next.$2,
      );
    },
  );

  ref.listen<int?>(
    authStateProvider.select((s) => s.user?.id),
    (prev, next) {
      if (prev != next) {
        notifier.resetOnAccountChange();
      }
    },
  );

  return notifier;
});
