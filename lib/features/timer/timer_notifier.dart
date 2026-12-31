import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/utils/json_utils.dart';
import '../../core/utils/study_day_helper.dart';
import '../../data/models/subject_model.dart';
import '../../data/repositories/subject_repository.dart';
import '../../data/repositories/timer_repository.dart';
import '../../data/repositories/offline_sync_repository.dart';
import '../auth/auth_notifier.dart';
import '../settings/settings_notifier.dart';
import 'offline_sync_notifier.dart';
import 'timer_session_store.dart';

final timerRepositoryProvider = Provider<TimerRepository>((ref) {
  return TimerRepository();
});

final timerSessionStoreProvider = Provider<TimerSessionStore>((ref) {
  return TimerSessionStore();
});

class TimerState {
  final bool isRunning;
  final bool isPaused;
  final int sessionElapsedMs;
  final int lastSyncedSessionElapsedMs;
  final int todayTotalMs;
  final int sessionRestMs;
  final int todayRestMs;
  final int dailyGoalMinutes;
  final SubjectModel? currentSubject;
  final List<SubjectModel> subjects;
  final DateTime? sessionStartAt;
  final DateTime? restStartAt;
  final String lastStudyDate;
  final int studiconId;
  final DateTime? lastServerSyncAt;

  const TimerState({
    this.isRunning = false,
    this.isPaused = false,
    this.sessionElapsedMs = 0,
    this.lastSyncedSessionElapsedMs = 0,
    this.todayTotalMs = 0,
    this.sessionRestMs = 0,
    this.todayRestMs = 0,
    this.dailyGoalMinutes = 360,
    this.currentSubject,
    this.subjects = const [],
    this.sessionStartAt,
    this.restStartAt,
    this.lastStudyDate = '',
    this.studiconId = -1,
    this.lastServerSyncAt,
  });

  TimerState copyWith({
    bool? isRunning,
    bool? isPaused,
    int? sessionElapsedMs,
    int? lastSyncedSessionElapsedMs,
    int? todayTotalMs,
    int? sessionRestMs,
    int? todayRestMs,
    int? dailyGoalMinutes,
    SubjectModel? currentSubject,
    List<SubjectModel>? subjects,
    DateTime? sessionStartAt,
    DateTime? restStartAt,
    String? lastStudyDate,
    int? studiconId,
    DateTime? lastServerSyncAt,
    bool clearSessionStartAt = false,
    bool clearRestStartAt = false,
    bool clearCurrentSubject = false,
  }) {
    return TimerState(
      isRunning: isRunning ?? this.isRunning,
      isPaused: isPaused ?? this.isPaused,
      sessionElapsedMs: sessionElapsedMs ?? this.sessionElapsedMs,
      lastSyncedSessionElapsedMs:
          lastSyncedSessionElapsedMs ?? this.lastSyncedSessionElapsedMs,
      todayTotalMs: todayTotalMs ?? this.todayTotalMs,
      sessionRestMs: sessionRestMs ?? this.sessionRestMs,
      todayRestMs: todayRestMs ?? this.todayRestMs,
      dailyGoalMinutes: dailyGoalMinutes ?? this.dailyGoalMinutes,
      currentSubject:
          clearCurrentSubject ? null : (currentSubject ?? this.currentSubject),
      subjects: subjects ?? this.subjects,
      sessionStartAt:
          clearSessionStartAt ? null : (sessionStartAt ?? this.sessionStartAt),
      restStartAt: clearRestStartAt ? null : (restStartAt ?? this.restStartAt),
      lastStudyDate: lastStudyDate ?? this.lastStudyDate,
      studiconId: studiconId ?? this.studiconId,
      lastServerSyncAt: lastServerSyncAt ?? this.lastServerSyncAt,
    );
  }
}

/// Focus time that still has to reach `/study/stop`, captured **before** the
/// local state is reset.
class _FocusCapture {
  const _FocusCapture({
    required this.studyMs,
    required this.startAt,
    required this.subject,
  });

  final int studyMs;
  final DateTime startAt;
  final SubjectModel subject;
}

class TimerNotifier extends StateNotifier<TimerState> {
  final TimerRepository _timerRepository;
  final SubjectRepository _subjectRepository;
  final OfflineSyncRepository? _offlineSyncRepository;
  final TimerSessionStore _sessionStore;
  final VoidCallback? _onSessionEnqueued;
  final Duration _syncStopTimeout;
  Timer? _ticker;
  Timer? _dayResetTimer;
  Timer? _reconcileTimer;
  int _dayResetHour;
  int _accumulatedSessionMs = 0;
  int _accumulatedRestMs = 0;
  bool _reconciling = false;
  bool _hasLoadedServerOnce = false;
  int _serverTodayTotalMs = 0;
  int _serverTodayRestMs = 0;
  int _pendingTodayMs = 0;
  Map<int, int> _pendingBySubject = {};
  List<SubjectModel> _baseSubjects = const [];

  /// Whether the server has ever confirmed this session as running.
  bool _serverConfirmedSession = false;

  /// Bumped whenever a start/pause/stop transition happens so late responses
  /// never overwrite a newer session's state.
  int _startGeneration = 0;
  /// Bumped on logout / account switch so in-flight fetches from a prior
  /// session never repopulate state afterwards.
  int _sessionGeneration = 0;
  String _language;
  String _timezone;
  Duration _gmtOffset;
  int? _ownerUserId;

  /// Completes once the persisted session (if any) has been restored and the
  /// first server reconciliation finished.
  late final Future<void> ready;

  TimerNotifier({
    required TimerRepository timerRepository,
    required SubjectRepository subjectRepository,
    OfflineSyncRepository? offlineSyncRepository,
    TimerSessionStore? sessionStore,
    VoidCallback? onSessionEnqueued,
    Duration syncStopTimeout = const Duration(seconds: 12),
    int userStudiconId = -1,
    int? ownerUserId,
    int dayResetHour = 5,
    String? initialSubjectTitle,
    String language = 'en',
    String timezone = 'America/Sao_Paulo',
    Duration? gmtOffset,
  })  : _timerRepository = timerRepository,
        _subjectRepository = subjectRepository,
        _offlineSyncRepository = offlineSyncRepository,
        _sessionStore = sessionStore ?? TimerSessionStore(),
        _onSessionEnqueued = onSessionEnqueued,
        _syncStopTimeout = syncStopTimeout,
        _ownerUserId = ownerUserId,
        _dayResetHour = dayResetHour,
        _language = language,
        _timezone = timezone,
        _gmtOffset = gmtOffset ?? DateTime.now().timeZoneOffset,
        super(TimerState(
          studiconId: userStudiconId,
          lastStudyDate: StudyDayHelper.studyDateYmd(
            DateTime.now(),
            gmtOffset: gmtOffset ?? DateTime.now().timeZoneOffset,
            resetHour: dayResetHour,
          ),
        )) {
    loadSubjects();
    _dayResetTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      _checkStudyDateReset();
    });
    ready = _bootstrap();
  }

  String _studyDateYmd([DateTime? instant]) => StudyDayHelper.studyDateYmd(
        instant ?? DateTime.now(),
        gmtOffset: _gmtOffset,
        resetHour: _dayResetHour,
      );

  String _studyDateNoPad([DateTime? instant]) =>
      OfflineSyncRepository.studyDateNoPadFromYmd(_studyDateYmd(instant));

  Future<({int totalMs, Map<int, int> bySubject})> _readPendingOverlay(
    String targetDateNoPad,
  ) async {
    final repo = _offlineSyncRepository;
    if (repo == null) return (totalMs: 0, bySubject: const <int, int>{});
    try {
      final pending = await repo.getPendingSessions(userId: _ownerUserId);
      int total = 0;
      final bySubject = <int, int>{};
      for (final s in pending) {
        final sDate =
            s.studyDate ?? OfflineSyncRepository.formatStudyDateNoPad(s.startAt);
        if (sDate != targetDateNoPad) continue;
        total += s.studyMs;
        bySubject[s.subjectId] = (bySubject[s.subjectId] ?? 0) + s.studyMs;
      }
      return (totalMs: total, bySubject: bySubject);
    } catch (_) {
      return (totalMs: 0, bySubject: const <int, int>{});
    }
  }

  List<SubjectModel> _applyOverlayToSubjects(
    List<SubjectModel> base,
    Map<int, int> pendingBySubject,
  ) {
    if (pendingBySubject.isEmpty) return base;
    return base
        .map((s) {
          final extra = pendingBySubject[s.id] ?? 0;
          return extra > 0 ? s.copyWith(studyMs: s.studyMs + extra) : s;
        })
        .toList();
  }

  Future<void> _bootstrap() async {
    final snapshot = await _sessionStore.load();
    if (!mounted) return;
    if (snapshot != null) {
      _restoreFromSnapshot(snapshot);
    }
    await reconcileWithServer();
    if (!mounted) return;
    if (state.isRunning) _ensureReconcileTimer();
  }

  void _ensureReconcileTimer() {
    _reconcileTimer ??= Timer.periodic(const Duration(seconds: 60), (_) {
      reconcileWithServer();
    });
  }

  void _cancelReconcileTimer() {
    _reconcileTimer?.cancel();
    _reconcileTimer = null;
  }

  void _restoreFromSnapshot(TimerSessionSnapshot snapshot) {
    final startAt = snapshot.startAt.toLocal();
    final elapsed = DateTime.now().difference(startAt).inMilliseconds;
    final subject = _findSubject(snapshot.subjectId, snapshot.subjectTitle);

    _accumulatedSessionMs = 0;
    _accumulatedRestMs = 0;

    state = state.copyWith(
      isRunning: true,
      isPaused: false,
      sessionStartAt: startAt,
      sessionElapsedMs: elapsed > 0 ? elapsed : 0,
      todayTotalMs: state.todayTotalMs > elapsed ? state.todayTotalMs : elapsed,
      currentSubject: subject ?? state.currentSubject,
    );
    _serverConfirmedSession = false;
    _startTicker();
    debugPrint(
        '[timer] restored local session started at ${snapshot.startAt.toIso8601String()}');
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      _handleTick();
    });
    _ensureReconcileTimer();
  }

  SubjectModel? _findSubject(int id, String title) {
    for (final subject in state.subjects) {
      if (subject.id == id) return subject;
    }
    for (final subject in state.subjects) {
      if (subject.title == title) return subject;
    }
    return null;
  }

  /// Reconciles the local timer with the session YPT has open on the server.
  ///
  /// Prefers `POST /user/v2/reload/info` (where `p.is` and `dl.sm + dl.ad`
  /// actually live), and falls back to `GET /logs/day` when `reload/info` is
  /// unavailable.
  Future<void> reconcileWithServer() async {
    if (_reconciling) return;
    _reconciling = true;
    final sessionGen = _sessionGeneration;
    try {
      final reload =
          await _timerRepository.fetchReloadInfo(includeSubjects: false);
      if (!mounted || sessionGen != _sessionGeneration) return;
      if (reload != null && (reload['p'] is Map || reload['dl'] is Map)) {
        final p = reload['p'] is Map
            ? Map<String, dynamic>.from(reload['p'] as Map)
            : null;
        final dl = reload['dl'] is Map
            ? Map<String, dynamic>.from(reload['dl'] as Map)
            : null;
        final rawIsStudying = p?['is'] ?? dl?['is'];
        final hasSm = dl?['sm'] != null;
        final hasAd = dl?['ad'] != null;
        final serverTotalMs = dl != null && (hasSm || hasAd)
            ? safeInt(dl['sm']) + safeInt(dl['ad'])
            : (dl?['tp'] != null
                ? safeInt(dl?['tp'])
                : safeInt(p?['tm']));

        if (rawIsStudying is bool) {
          if (rawIsStudying && !state.isRunning) {
            if (state.isPaused) return;
            if (serverTotalMs > _serverTodayTotalMs) {
              _serverTodayTotalMs = serverTotalMs;
            }
            final mergedDl = <String, dynamic>{
              if (dl != null) ...dl,
              'st': p?['st'] ?? dl?['st'],
              'sb': p?['sb'] ?? dl?['sb'],
            };
            await _adoptServerSession(mergedDl);
            return;
          } else if (!rawIsStudying && state.isRunning) {
            final serverStop = _parseServerInstant(p?['sp'] ?? dl?['sp']);
            final startAt = state.sessionStartAt;
            final serverSawTheStop = serverStop != null &&
                startAt != null &&
                serverStop.isAfter(startAt);
            if (_serverConfirmedSession || serverSawTheStop) {
              await _stopFromServer();
            } else {
              debugPrint(
                '[timer] reload/info reports no active session; keeping local '
                'session instead of stopping it',
              );
            }
            return;
          } else if (!rawIsStudying && !state.isRunning && !state.isPaused) {
            if ((dl != null || p?['tm'] != null) &&
                serverTotalMs != _serverTodayTotalMs) {
              _serverTodayTotalMs = serverTotalMs;
              await loadSubjects();
            }
            return;
          }
        }
        return;
      }

      // Backward-compatible fallback to GET /logs/day for callers/tests without
      // reload/info payloads.
      final log = await _timerRepository.fetchDailyLog(
        DateTime.now(),
        gmtOffset: _gmtOffset,
        resetHour: _dayResetHour,
      );
      if (!mounted || sessionGen != _sessionGeneration) return;
      final dl = log?['dl'];
      if (dl is! Map) return;

      final isStudying = dl['is'];
      if (isStudying is! bool) return;

      if (isStudying && !state.isRunning) {
        if (state.isPaused) return;
        await _adoptServerSession(Map<String, dynamic>.from(dl));
      } else if (!isStudying && state.isRunning) {
        final serverStop = _parseServerInstant(dl['sp']);
        final startAt = state.sessionStartAt;
        final serverSawTheStop = serverStop != null &&
            startAt != null &&
            serverStop.isAfter(startAt);

        if (_serverConfirmedSession || serverSawTheStop) {
          await _stopFromServer();
        } else {
          debugPrint(
            '[timer] day log still reports no active session; keeping the local '
            'session instead of stopping it',
          );
        }
      }
    } catch (_) {
    } finally {
      _reconciling = false;
    }
  }

  Future<void> _adoptServerSession(Map<String, dynamic> dl) async {
    if (state.isPaused) return;
    final startAt = _parseServerInstant(dl['st']) ?? DateTime.now();
    final subject =
        _findSubject(-1, _lastSessionSubject(dl)) ?? state.currentSubject;
    final rawElapsed = DateTime.now().difference(startAt).inMilliseconds;
    final elapsed = rawElapsed > 0 ? rawElapsed : 0;

    _accumulatedSessionMs = 0;
    _accumulatedRestMs = 0;

    state = state.copyWith(
      isRunning: true,
      isPaused: false,
      sessionStartAt: startAt,
      sessionElapsedMs: elapsed,
      todayTotalMs: math.max(_serverTodayTotalMs + elapsed, state.todayTotalMs),
      currentSubject: subject ?? state.currentSubject,
    );
    _serverConfirmedSession = true;
    _startTicker();
    await _saveSnapshot();
    debugPrint(
        '[timer] adopted active ypt session started at ${startAt.toIso8601String()}');
  }

  Future<void> _stopFromServer() async {
    final wasServerConfirmed = _serverConfirmedSession;
    final unsynced = wasServerConfirmed ? null : _captureFocusSync();

    _ticker?.cancel();
    _cancelReconcileTimer();
    _accumulatedSessionMs = 0;
    _accumulatedRestMs = 0;
    _serverConfirmedSession = false;

    if (unsynced != null &&
        unsynced.studyMs > 0 &&
        _offlineSyncRepository != null) {
      await _enqueueOfflineSlice(
        capture: unsynced,
        serverStarted: false,
      );
    }

    if (!mounted) return;
    state = state.copyWith(
      isRunning: false,
      isPaused: false,
      sessionElapsedMs: 0,
      lastSyncedSessionElapsedMs: 0,
      sessionRestMs: 0,
      clearSessionStartAt: true,
      clearRestStartAt: true,
    );
    await _sessionStore.clear();
    debugPrint('[timer] ypt reports no active session; local timer cleared');
  }

  DateTime? _parseServerInstant(dynamic raw) {
    if (raw is! String || raw.trim().isEmpty) return null;
    return DateTime.tryParse(raw.trim())?.toLocal();
  }

  String _lastSessionSubject(Map<String, dynamic> dl) {
    final sessions = dl['ls'];
    if (sessions is List && sessions.isNotEmpty) {
      final last = sessions.last;
      if (last is Map && last['sb'] is String) return last['sb'] as String;
    }
    final single = dl['sb'];
    return single is String ? single : '';
  }

  Future<void> _saveSnapshot() async {
    if (!mounted) return;
    final subject = state.currentSubject;
    final startAt = state.sessionStartAt;
    if (subject == null || startAt == null || !state.isRunning) return;
    await _sessionStore.save(TimerSessionSnapshot(
      subjectId: subject.id,
      subjectTitle: subject.title,
      startAt: startAt.toUtc(),
    ));
  }

  void setLocale({
    String? language,
    String? timezone,
    Duration? gmtOffset,
  }) {
    final nextLanguage = language ?? _language;
    final nextTimezone = timezone ?? _timezone;
    final nextOffset = gmtOffset ?? _gmtOffset;
    if (nextLanguage == _language &&
        nextTimezone == _timezone &&
        nextOffset == _gmtOffset) {
      return;
    }
    _language = nextLanguage;
    _timezone = nextTimezone;
    _gmtOffset = nextOffset;
    _checkStudyDateReset();
    loadSubjects();
  }

  void updateStudiconId(int newStudiconId) {
    if (state.studiconId != newStudiconId) {
      state = state.copyWith(studiconId: newStudiconId);
    }
  }

  void handleLogout() {
    _sessionGeneration++;
    _ticker?.cancel();
    _cancelReconcileTimer();
    _accumulatedSessionMs = 0;
    _accumulatedRestMs = 0;
    _serverConfirmedSession = false;
    _hasLoadedServerOnce = false;
    _serverTodayTotalMs = 0;
    _serverTodayRestMs = 0;
    _pendingTodayMs = 0;
    _pendingBySubject = {};
    _baseSubjects = const [];
    _ownerUserId = null;
    _sessionStore.clear();
    state = TimerState(
      studiconId: -1,
      lastStudyDate: _studyDateYmd(),
    );
  }

  bool get hasActiveSession => state.isRunning || state.isPaused;

  /// Attaches an authenticated user ID when auth hydrates after an unowned
  /// local session is already running or paused, without resetting the timer.
  void adoptUserId({
    required int userId,
    int studiconId = -1,
  }) {
    _ownerUserId = userId;
    if (studiconId > 0 && state.studiconId != studiconId) {
      state = state.copyWith(studiconId: studiconId);
    }
  }

  /// Resets in-memory state when a user signs in or switches accounts and
  /// immediately refreshes that account's subjects and active server session.
  Future<void> handleAccountChanged({
    required int userId,
    int studiconId = -1,
  }) async {
    final sessionGen = ++_sessionGeneration;
    _ticker?.cancel();
    _cancelReconcileTimer();
    _accumulatedSessionMs = 0;
    _accumulatedRestMs = 0;
    _serverConfirmedSession = false;
    _hasLoadedServerOnce = false;
    _serverTodayTotalMs = 0;
    _serverTodayRestMs = 0;
    _pendingTodayMs = 0;
    _pendingBySubject = {};
    _baseSubjects = const [];
    _ownerUserId = userId;
    await _sessionStore.clear();
    if (!mounted || sessionGen != _sessionGeneration) return;
    state = TimerState(
      studiconId: studiconId,
      lastStudyDate: _studyDateYmd(),
    );
    await loadSubjects();
    if (!mounted || sessionGen != _sessionGeneration) return;
    await reconcileWithServer();
  }

  void setDayResetHour(int hour) {
    if (_dayResetHour == hour) return;
    _dayResetHour = hour;
    _checkStudyDateReset();
  }

  void _checkStudyDateReset() {
    final currentStudyDate = _studyDateYmd();
    if (state.lastStudyDate.isNotEmpty &&
        state.lastStudyDate != currentStudyDate) {
      _serverTodayTotalMs = 0;
      _serverTodayRestMs = 0;
      _pendingTodayMs = 0;
      _pendingBySubject = {};
      _baseSubjects =
          _baseSubjects.map((s) => s.copyWith(studyMs: 0)).toList();
      final resetSubjects =
          state.subjects.map((s) => s.copyWith(studyMs: 0)).toList();
      final resetCurrent = state.currentSubject?.copyWith(studyMs: 0);
      state = state.copyWith(
        todayTotalMs: 0,
        todayRestMs: 0,
        subjects: resetSubjects,
        currentSubject: resetCurrent,
        lastStudyDate: currentStudyDate,
      );
      loadSubjects();
    }
  }

  Future<void> loadSubjects() async {
    final sessionGen = _sessionGeneration;
    final currentStudyDate = _studyDateYmd();
    final currentStudyDateNoPad = _studyDateNoPad();
    try {
      final result = await _subjectRepository.fetchSubjectsData(
        language: _language,
        timezone: _timezone,
        gmtOffset: _gmtOffset,
      );
      if (!mounted || sessionGen != _sessionGeneration) return;

      final pending = await _readPendingOverlay(currentStudyDateNoPad);
      if (!mounted || sessionGen != _sessionGeneration) return;
      _pendingTodayMs = pending.totalMs;
      _pendingBySubject = pending.bySubject;

      final bool isSameStudyDay =
          state.lastStudyDate.isEmpty || state.lastStudyDate == currentStudyDate;

      if (!result.fromCache) {
        _hasLoadedServerOnce = true;
        _serverTodayTotalMs = result.todayTotalMs;
        _serverTodayRestMs = result.todayRestMs;
        if (result.subjects.isNotEmpty) {
          _baseSubjects = result.subjects;
        }
      } else if (!_hasLoadedServerOnce || !isSameStudyDay) {
        _serverTodayTotalMs = 0;
        _serverTodayRestMs = 0;
        if (result.subjects.isNotEmpty) {
          _baseSubjects = result.subjects;
        }
      } else if (_baseSubjects.isEmpty && result.subjects.isNotEmpty) {
        _baseSubjects = result.subjects;
      }

      final baseList = result.subjects.isNotEmpty
          ? (result.fromCache && _baseSubjects.isNotEmpty
              ? _baseSubjects
              : result.subjects)
          : (_baseSubjects.isNotEmpty ? _baseSubjects : state.subjects);
      final subjects = _applyOverlayToSubjects(baseList, _pendingBySubject);

      final current = subjects.isNotEmpty
          ? (state.currentSubject != null &&
                  subjects.any((s) => s.id == state.currentSubject!.id)
              ? subjects.firstWhere((s) => s.id == state.currentSubject!.id)
              : subjects.first)
          : null;

      final combinedTodayTotal = _serverTodayTotalMs + _pendingTodayMs;
      final effectiveTodayTotal = (state.isRunning || state.isPaused)
          ? math.max(state.todayTotalMs, combinedTodayTotal)
          : combinedTodayTotal;

      state = state.copyWith(
        subjects: subjects,
        currentSubject: (state.isRunning && state.currentSubject != null)
            ? state.currentSubject
            : current,
        clearCurrentSubject: !state.isRunning && current == null,
        todayTotalMs: effectiveTodayTotal,
        todayRestMs: (state.isRunning && state.isPaused)
            ? state.todayRestMs
            : _serverTodayRestMs,
        lastStudyDate: currentStudyDate,
        lastServerSyncAt: !result.fromCache ? DateTime.now() : null,
      );
    } catch (_) {
      if (!mounted || sessionGen != _sessionGeneration) return;
      // Do not fabricate fake offline subjects (id: 1) that can never sync.
      final pending = await _readPendingOverlay(currentStudyDateNoPad);
      if (!mounted || sessionGen != _sessionGeneration) return;
      _pendingTodayMs = pending.totalMs;
      _pendingBySubject = pending.bySubject;
      final subjects = _baseSubjects.isNotEmpty
          ? _applyOverlayToSubjects(_baseSubjects, _pendingBySubject)
          : state.subjects;
      final combinedTodayTotal = _serverTodayTotalMs + _pendingTodayMs;
      state = state.copyWith(
        subjects: subjects,
        todayTotalMs: (state.isRunning || state.isPaused)
            ? math.max(state.todayTotalMs, combinedTodayTotal)
            : combinedTodayTotal,
      );
    }
  }

  void selectSubject(SubjectModel subject) {
    if (state.isRunning || state.isPaused) return;
    state = state.copyWith(
      currentSubject: subject,
      sessionElapsedMs: 0,
      lastSyncedSessionElapsedMs: 0,
    );
  }

  void setDailyGoalMinutes(int minutes) {
    state = state.copyWith(dailyGoalMinutes: minutes);
  }

  Future<void> startStudy({int? taskId}) async {
    _checkStudyDateReset();
    if (state.currentSubject == null) {
      return;
    }
    final now = DateTime.now();
    final previous = state;

    _serverConfirmedSession = false;
    final generation = ++_startGeneration;

    _accumulatedSessionMs = state.sessionElapsedMs;
    _accumulatedRestMs = 0;

    state = state.copyWith(
      isRunning: true,
      isPaused: false,
      sessionStartAt: now,
      restStartAt: null,
      sessionRestMs: 0,
      clearRestStartAt: true,
    );

    _ticker?.cancel();
    _startTicker();
    await _saveSnapshot();

    try {
      final accepted = await _timerRepository.startStudy(
        subjectTitle: previous.currentSubject!.title,
        subjectId: previous.currentSubject!.id,
        startAt: now,
        taskId: taskId,
      );
      if (accepted) _serverConfirmedSession = true;
      if (generation != _startGeneration) return;
      if (!accepted) await _rollbackStart(previous);
    } catch (_) {
      if (generation == _startGeneration) _serverConfirmedSession = false;
    }
  }

  /// Reverts an optimistic start the server explicitly refused.
  Future<void> _rollbackStart(TimerState previous) async {
    _ticker?.cancel();
    _cancelReconcileTimer();
    _accumulatedSessionMs = previous.sessionElapsedMs;
    _accumulatedRestMs = 0;
    _serverConfirmedSession = false;
    state = state.copyWith(
      isRunning: false,
      isPaused: previous.isPaused,
      sessionElapsedMs: previous.sessionElapsedMs,
      lastSyncedSessionElapsedMs: previous.lastSyncedSessionElapsedMs,
      sessionRestMs: previous.sessionRestMs,
      sessionStartAt: previous.sessionStartAt,
      restStartAt: previous.restStartAt,
      clearSessionStartAt: previous.sessionStartAt == null,
      clearRestStartAt: previous.restStartAt == null,
    );
    await _sessionStore.clear();
  }

  void _handleTick() {
    _checkStudyDateReset();
    final now = DateTime.now();

    if (state.isPaused) {
      if (state.restStartAt != null) {
        final elapsedRest = now.difference(state.restStartAt!).inMilliseconds;
        final newRestMs = _accumulatedRestMs + elapsedRest;
        final delta = newRestMs - state.sessionRestMs;
        state = state.copyWith(
          sessionRestMs: newRestMs,
          todayRestMs: state.todayRestMs + (delta > 0 ? delta : 0),
        );
      } else {
        final newRestMs = state.sessionRestMs + 1000;
        final newTodayRestMs = state.todayRestMs + 1000;
        state = state.copyWith(
          sessionRestMs: newRestMs,
          todayRestMs: newTodayRestMs,
        );
      }
      return;
    }

    if (state.sessionStartAt != null) {
      final elapsedInSegment =
          now.difference(state.sessionStartAt!).inMilliseconds;
      final newSessionMs = _accumulatedSessionMs + elapsedInSegment;
      final delta = newSessionMs - state.sessionElapsedMs;
      state = state.copyWith(
        sessionElapsedMs: newSessionMs,
        todayTotalMs: state.todayTotalMs + (delta > 0 ? delta : 0),
      );
    } else {
      final newSessionMs = state.sessionElapsedMs + 1000;
      final newTodayMs = state.todayTotalMs + 1000;
      state = state.copyWith(
        sessionElapsedMs: newSessionMs,
        todayTotalMs: newTodayMs,
      );
    }
  }

  _FocusCapture? _captureFocusSync() {
    final currentSub = state.currentSubject;
    if (currentSub == null) return null;
    int elapsed = state.sessionElapsedMs - state.lastSyncedSessionElapsedMs;
    final now = DateTime.now();
    if (elapsed <= 0 && state.sessionStartAt != null) {
      elapsed = now.difference(state.sessionStartAt!).inMilliseconds;
    }
    if (elapsed <= 0 && !state.isRunning) return null;
    final safeElapsed = elapsed > 0 ? elapsed : 0;
    final startAt = state.sessionStartAt ??
        now.subtract(Duration(milliseconds: safeElapsed));
    return _FocusCapture(
      studyMs: safeElapsed,
      startAt: startAt,
      subject: currentSub,
    );
  }

  Future<void> _enqueueOfflineSlice({
    required _FocusCapture capture,
    required bool serverStarted,
  }) async {
    final stopAt = capture.startAt.add(Duration(milliseconds: capture.studyMs));
    final studyDateNoPad = _studyDateNoPad(capture.startAt);
    await _offlineSyncRepository?.enqueueSession(
      subjectId: capture.subject.id,
      subjectTitle: capture.subject.title,
      startAt: capture.startAt,
      stopAt: stopAt,
      studyMs: capture.studyMs,
      serverStarted: serverStarted,
      studyDate: studyDateNoPad,
      ownerUserId: _ownerUserId,
    );

    if (studyDateNoPad == _studyDateNoPad()) {
      _pendingTodayMs += capture.studyMs;
      _pendingBySubject = Map<int, int>.from(_pendingBySubject);
      _pendingBySubject[capture.subject.id] =
          (_pendingBySubject[capture.subject.id] ?? 0) + capture.studyMs;

      if (mounted) {
        final updatedSubjects = _baseSubjects.isNotEmpty
            ? _applyOverlayToSubjects(_baseSubjects, _pendingBySubject)
            : state.subjects
                .map((s) => s.id == capture.subject.id
                    ? s.copyWith(studyMs: s.studyMs + capture.studyMs)
                    : s)
                .toList();
        final updatedCurrent = state.currentSubject?.id == capture.subject.id
            ? updatedSubjects.firstWhere(
                (s) => s.id == capture.subject.id,
                orElse: () => capture.subject
                    .copyWith(studyMs: capture.subject.studyMs + capture.studyMs),
              )
            : state.currentSubject;
        state = state.copyWith(
          subjects: updatedSubjects,
          currentSubject: updatedCurrent,
          todayTotalMs: math.max(
            state.todayTotalMs,
            _serverTodayTotalMs + _pendingTodayMs,
          ),
        );
      }
    }

    _onSessionEnqueued?.call();
  }

  Future<void> _syncCompletedFocusSession({
    _FocusCapture? capture,
    required bool serverStarted,
    Duration? timeout,
  }) async {
    final pending = capture ?? _captureFocusSync();
    if (pending == null) return;

    final generationAtCall = _startGeneration;
    final currentSub = pending.subject;
    final safeElapsed = pending.studyMs;
    final startAt = pending.startAt;
    final stopAt = startAt.add(Duration(milliseconds: safeElapsed));
    final effectiveTimeout = timeout ?? _syncStopTimeout;

    StudySubmitResult res;
    try {
      res = await _timerRepository
          .stopStudyDetailed(
            subjectTitle: currentSub.title,
            subjectId: currentSub.id,
            startAt: startAt,
            stopAt: stopAt,
            studyMs: safeElapsed,
          )
          .timeout(
            effectiveTimeout,
            onTimeout: () => const StudySubmitResult.transientError(
              code: 'TIMEOUT',
              message: 'Timed out waiting for server.',
            ),
          );
    } catch (e) {
      res = StudySubmitResult.transientError(message: e.toString());
    }

    if (res.succeeded) {
      final dl = res.data?['dl'] as Map<String, dynamic>?;
      final hasSm = dl?['sm'] != null;
      final hasAd = dl?['ad'] != null;
      final serverTotalMs = (hasSm || hasAd)
          ? safeInt(dl?['sm']) + safeInt(dl?['ad'])
          : safeInt(dl?['tp']);

      if (_baseSubjects.isNotEmpty) {
        _baseSubjects = _baseSubjects.map((s) {
          if (s.id == currentSub.id) {
            return s.copyWith(studyMs: s.studyMs + safeElapsed);
          }
          return s;
        }).toList();
      }

      if (serverTotalMs > 0) {
        _serverTodayTotalMs = serverTotalMs;
      }

      if (!mounted) return;
      final updatedSubjects = _baseSubjects.isNotEmpty
          ? _applyOverlayToSubjects(_baseSubjects, _pendingBySubject)
          : state.subjects.map((s) {
              if (s.id == currentSub.id) {
                return s.copyWith(studyMs: s.studyMs + safeElapsed);
              }
              return s;
            }).toList();

      final isCurrentGeneration = generationAtCall == _startGeneration;
      final nextTodayTotal = serverTotalMs > 0
          ? _serverTodayTotalMs + _pendingTodayMs
          : state.todayTotalMs;

      state = state.copyWith(
        lastSyncedSessionElapsedMs: isCurrentGeneration
            ? state.sessionElapsedMs
            : state.lastSyncedSessionElapsedMs,
        subjects: updatedSubjects,
        todayTotalMs: isCurrentGeneration
            ? nextTodayTotal
            : math.max(state.todayTotalMs, nextTodayTotal),
        currentSubject: state.currentSubject?.id == currentSub.id
            ? updatedSubjects.firstWhere(
                (s) => s.id == currentSub.id,
                orElse: () => currentSub.copyWith(
                    studyMs: currentSub.studyMs + safeElapsed),
              )
            : state.currentSubject,
        lastServerSyncAt: DateTime.now(),
      );
    } else {
      if (mounted && generationAtCall == _startGeneration) {
        state = state.copyWith(
          lastSyncedSessionElapsedMs: state.sessionElapsedMs,
        );
      }
      await _enqueueOfflineSlice(
        capture: pending,
        serverStarted: serverStarted,
      );
    }
  }

  Future<void> pauseStudy() async {
    final now = DateTime.now();
    final pending = _captureFocusSync();
    final wasServerStarted = _serverConfirmedSession;
    _startGeneration++;
    _serverConfirmedSession = false;

    _accumulatedRestMs = 0;
    _accumulatedSessionMs = state.sessionElapsedMs;

    state = state.copyWith(
      isRunning: false,
      isPaused: true,
      sessionStartAt: null,
      restStartAt: now,
      sessionRestMs: 0,
      lastSyncedSessionElapsedMs: state.sessionElapsedMs,
      clearSessionStartAt: true,
    );

    _ticker?.cancel();
    _cancelReconcileTimer();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      _handleTick();
    });
    await _sessionStore.clear();

    if (pending != null) {
      await _syncCompletedFocusSession(
        capture: pending,
        serverStarted: wasServerStarted,
      );
    }
  }

  Future<void> stopStudy({Duration? timeout}) async {
    _ticker?.cancel();
    _cancelReconcileTimer();

    final pending = _captureFocusSync();
    final wasServerStarted = _serverConfirmedSession;
    _startGeneration++;
    _serverConfirmedSession = false;

    _accumulatedSessionMs = 0;
    _accumulatedRestMs = 0;

    state = state.copyWith(
      isRunning: false,
      isPaused: false,
      sessionElapsedMs: 0,
      lastSyncedSessionElapsedMs: 0,
      sessionRestMs: 0,
      sessionStartAt: null,
      restStartAt: null,
      clearSessionStartAt: true,
      clearRestStartAt: true,
    );
    await _sessionStore.clear();

    if (pending != null) {
      await _syncCompletedFocusSession(
        capture: pending,
        serverStarted: wasServerStarted,
        timeout: timeout,
      );
    }
  }

  Future<SubjectModel?> createSubject(String title, int colorInt) async {
    try {
      final newSubject = await _subjectRepository.createSubject(
        title: title,
        colorInt: colorInt,
      );
      if (_baseSubjects.isNotEmpty) {
        _baseSubjects = [..._baseSubjects, newSubject];
      }
      final updatedList = [...state.subjects, newSubject];
      state = state.copyWith(
        subjects: updatedList,
        currentSubject: newSubject,
      );
      return newSubject;
    } catch (_) {
      return null;
    }
  }

  Future<void> deleteSubject(int subjectId) async {
    _baseSubjects = _baseSubjects.where((s) => s.id != subjectId).toList();
    final updatedList = state.subjects.where((s) => s.id != subjectId).toList();
    final isDeletingCurrent = state.currentSubject?.id == subjectId;
    final newCurrent = isDeletingCurrent
        ? (updatedList.isNotEmpty ? updatedList.first : null)
        : state.currentSubject;

    state = state.copyWith(
      subjects: updatedList,
      currentSubject: newCurrent,
      clearCurrentSubject: newCurrent == null,
    );

    try {
      await _subjectRepository.cacheSubjects(
        _baseSubjects.isNotEmpty ? _baseSubjects : updatedList,
      );
      await _subjectRepository.deleteSubject(subjectId);
    } catch (_) {}
  }

  Future<void> updateSubject(SubjectModel subject) async {
    _baseSubjects =
        _baseSubjects.map((s) => s.id == subject.id ? subject : s).toList();
    final updatedList =
        state.subjects.map((s) => s.id == subject.id ? subject : s).toList();
    final newCurrent =
        state.currentSubject?.id == subject.id ? subject : state.currentSubject;

    state = state.copyWith(
      subjects: updatedList,
      currentSubject: newCurrent,
    );

    try {
      await _subjectRepository.cacheSubjects(
        _baseSubjects.isNotEmpty ? _baseSubjects : updatedList,
      );
      await _subjectRepository.updateSubject(subject);
    } catch (_) {}
  }

  Future<void> archiveSubject(int subjectId, bool isArchived) async {
    _baseSubjects = _baseSubjects.map((s) {
      if (s.id == subjectId) {
        return s.copyWith(isArchived: isArchived);
      }
      return s;
    }).toList();
    final updatedList = state.subjects.map((s) {
      if (s.id == subjectId) {
        return s.copyWith(isArchived: isArchived);
      }
      return s;
    }).toList();

    final activeList = updatedList.where((s) => !s.isArchived).toList();
    final newCurrent = (state.currentSubject?.id == subjectId && isArchived)
        ? (activeList.isNotEmpty ? activeList.first : null)
        : (state.currentSubject ??
            (activeList.isNotEmpty ? activeList.first : null));

    state = state.copyWith(
      subjects: updatedList,
      currentSubject: newCurrent,
      clearCurrentSubject: newCurrent == null,
    );

    try {
      await _subjectRepository.cacheSubjects(
        _baseSubjects.isNotEmpty ? _baseSubjects : updatedList,
      );
      await _subjectRepository.archiveSubject(subjectId, isArchived);
    } catch (_) {}
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _dayResetTimer?.cancel();
    _reconcileTimer?.cancel();
    super.dispose();
  }
}

final timerNotifierProvider =
    StateNotifierProvider<TimerNotifier, TimerState>((ref) {
  final timerRepo = ref.watch(timerRepositoryProvider);
  final subjectRepo = ref.watch(subjectRepositoryProvider);
  final offlineSyncRepo = ref.watch(offlineSyncRepositoryProvider);
  final sessionStore = ref.watch(timerSessionStoreProvider);
  final initialUser = ref.read(authStateProvider).user;
  final settings = ref.read(settingsNotifierProvider);
  final dayResetHour = settings.dayResetHour;

  final notifier = TimerNotifier(
    timerRepository: timerRepo,
    subjectRepository: subjectRepo,
    offlineSyncRepository: offlineSyncRepo,
    sessionStore: sessionStore,
    onSessionEnqueued: () {
      try {
        ref.read(offlineSyncNotifierProvider.notifier).loadPending();
      } catch (_) {}
    },
    userStudiconId: initialUser?.studiconId ?? -1,
    ownerUserId: initialUser?.id,
    dayResetHour: dayResetHour,
    gmtOffset: settings.selectedCountry.gmtOffsetDuration ??
        DateTime.now().timeZoneOffset,
    language: 'en',
    timezone: settings.selectedCountry.timezone,
  );

  ref.listen<DateTime?>(
    offlineSyncNotifierProvider.select((s) => s.lastSuccessfulSyncAt),
    (prev, next) {
      if (next != null && next != prev) {
        notifier.loadSubjects();
      }
    },
  );

  ref.listen(settingsNotifierProvider.select((s) => s.selectedCountry),
      (prev, next) {
    if (prev != next) {
      notifier.setLocale(
        language: 'en',
        timezone: next.timezone,
        gmtOffset: next.gmtOffsetDuration ?? DateTime.now().timeZoneOffset,
      );
    }
  });

  ref.listen<int>(settingsNotifierProvider.select((s) => s.dayResetHour),
      (prev, next) {
    if (next != prev) {
      notifier.setDayResetHour(next);
    }
  });

  ref.listen<int?>(authStateProvider.select((s) => s.user?.studiconId),
      (prev, next) {
    if (next != null && next != prev) {
      notifier.updateStudiconId(next);
    }
  });

  ref.listen<int?>(authStateProvider.select((s) => s.user?.id),
      (prev, next) {
    if (prev == next) return;
    if (next == null) {
      notifier.handleLogout();
      try {
        ref.read(offlineSyncNotifierProvider.notifier).loadPending();
      } catch (_) {}
    } else {
      final studiconId = ref.read(authStateProvider).user?.studiconId ?? -1;
      // Preserve an active unowned session if auth hydrates late (null -> id).
      if (prev == null && notifier.hasActiveSession) {
        notifier.adoptUserId(userId: next, studiconId: studiconId);
      } else {
        notifier.handleAccountChanged(userId: next, studiconId: studiconId);
      }
      try {
        ref.read(offlineSyncNotifierProvider.notifier).loadPending();
      } catch (_) {}
    }
  });

  return notifier;
});
