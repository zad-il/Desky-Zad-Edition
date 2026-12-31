import 'dart:async';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/utils/study_day_helper.dart';
import '../models/offline_session_model.dart';
import 'timer_repository.dart';

class SyncResult {
  final int totalSynced;
  final int totalFailed;
  final int remaining;
  final int needsAttentionCount;
  final bool hitAuthError;
  final bool hitTransientError;
  final String? lastErrorCode;
  final String? lastErrorMessage;

  const SyncResult({
    required this.totalSynced,
    required this.totalFailed,
    required this.remaining,
    this.needsAttentionCount = 0,
    this.hitAuthError = false,
    this.hitTransientError = false,
    this.lastErrorCode,
    this.lastErrorMessage,
  });
}

class OfflineSyncRepository {
  static const String _storageKey = 'desky_offline_study_sessions';
  final TimerRepository _timerRepository;
  final SharedPreferences? _prefs;
  final void Function(String? reason)? onAuthError;
  final void Function(String? reason)? onTransientError;
  final void Function()? onOnline;

  /// Guards fast SharedPreferences read/write operations so `enqueueSession`
  /// never blocks while HTTP requests inside `syncAllPending` are in flight.
  Future<void> _storageLock = Future<void>.value();

  /// Serializes the full `syncAllPending` read -> HTTP -> merge-write cycle so
  /// overlapping manual/auto drains never double-POST the same session.
  Future<void> _syncLock = Future<void>.value();

  OfflineSyncRepository({
    required TimerRepository timerRepository,
    SharedPreferences? prefs,
    this.onAuthError,
    this.onTransientError,
    this.onOnline,
  })  : _timerRepository = timerRepository,
        _prefs = prefs;

  static String formatStudyDateNoPad(DateTime date) =>
      '${date.year}-${date.month}-${date.day}';

  static String studyDateNoPadFromYmd(String ymd) {
    final parts = ymd.split('-');
    if (parts.length != 3) return ymd;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return ymd;
    return '$y-$m-$d';
  }

  Future<SharedPreferences> _getPrefs() async {
    return _prefs ?? await SharedPreferences.getInstance();
  }

  Future<T> _withStorageLock<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    final prev = _storageLock;
    _storageLock = prev.then((_) async {
      try {
        completer.complete(await action());
      } catch (e, st) {
        completer.completeError(e, st);
      }
    });
    return completer.future;
  }

  Future<T> _withSyncLock<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    final prev = _syncLock;
    _syncLock = prev.then((_) async {
      try {
        completer.complete(await action());
      } catch (e, st) {
        completer.completeError(e, st);
      }
    });
    return completer.future;
  }

  /// Decodes each queue item independently so one malformed entry never wipes
  /// the rest of the saved sessions.
  Future<List<OfflineSessionModel>> _readPendingUnlocked() async {
    try {
      final prefs = await _getPrefs();
      final rawList = prefs.getStringList(_storageKey) ?? const [];
      final sessions = <OfflineSessionModel>[];
      for (final item in rawList) {
        try {
          final decoded = jsonDecode(item);
          if (decoded is Map<String, dynamic>) {
            sessions.add(OfflineSessionModel.fromJson(decoded));
          } else if (decoded is Map) {
            sessions.add(
              OfflineSessionModel.fromJson(Map<String, dynamic>.from(decoded)),
            );
          }
        } catch (_) {
          // Skip malformed item without dropping valid entries.
        }
      }
      return sessions;
    } catch (_) {
      return [];
    }
  }

  Future<void> _writePendingUnlocked(List<OfflineSessionModel> list) async {
    final prefs = await _getPrefs();
    final stringList = list.map((s) => jsonEncode(s.toJson())).toList();
    await prefs.setStringList(_storageKey, stringList);
  }

  static bool _matchesOwner(OfflineSessionModel session, int? userId) {
    if (userId == null) return true;
    return session.ownerUserId == null || session.ownerUserId == userId;
  }

  Future<List<OfflineSessionModel>> getPendingSessions({int? userId}) {
    return _withStorageLock(() async {
      final all = await _readPendingUnlocked();
      if (userId == null) return all;
      return all.where((s) => _matchesOwner(s, userId)).toList();
    });
  }

  Future<void> enqueueSession({
    required int subjectId,
    required String subjectTitle,
    required DateTime startAt,
    required DateTime stopAt,
    required int studyMs,
    bool serverStarted = false,
    String? studyDate,
    int? ownerUserId,
  }) {
    return _withStorageLock(() async {
      final currentList = await _readPendingUnlocked();
      final newSession = OfflineSessionModel(
        id: '${DateTime.now().microsecondsSinceEpoch}_$subjectId',
        subjectId: subjectId,
        subjectTitle: subjectTitle,
        startAt: startAt,
        stopAt: stopAt,
        studyMs: studyMs,
        createdAt: DateTime.now(),
        serverStarted: serverStarted,
        studyDate: studyDate ?? formatStudyDateNoPad(startAt),
        ownerUserId: ownerUserId,
      );
      await _writePendingUnlocked([...currentList, newSession]);
    });
  }

  Future<void> removeSession(String id) {
    return _withStorageLock(() async {
      final currentList = await _readPendingUnlocked();
      final updated = currentList.where((s) => s.id != id).toList();
      await _writePendingUnlocked(updated);
    });
  }

  Future<void> discardSession(String id) => removeSession(id);

  Future<void> discardAllNeedsAttention({int? userId}) {
    return _withStorageLock(() async {
      final currentList = await _readPendingUnlocked();
      final updated = currentList
          .where((s) => !(s.needsAttention && _matchesOwner(s, userId)))
          .toList();
      await _writePendingUnlocked(updated);
    });
  }

  bool _sessionAlreadyInDailyLog(
    Map<String, dynamic>? reloadData,
    OfflineSessionModel session,
  ) {
    final dl = reloadData?['dl'];
    if (dl is! Map) return false;
    final ls = dl['ls'];
    if (ls is! List) return false;
    final targetMs = session.startAt.toUtc().millisecondsSinceEpoch;
    for (final entry in ls) {
      if (entry is! Map) continue;
      final sb = entry['sb']?.toString() ?? '';
      if (sb != session.subjectTitle) continue;
      final rawSt = entry['st'];
      DateTime? parsed;
      if (rawSt is num && rawSt > 0) {
        final intVal = rawSt.toInt();
        final ms = intVal < 100000000000 ? intVal * 1000 : intVal;
        parsed = DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
      } else if (rawSt is String && rawSt.trim().isNotEmpty) {
        // Treat naive timestamps without an explicit zone as UTC.
        parsed = StudyDayHelper.parseInstant(
          rawSt.trim(),
          gmtOffset: Duration.zero,
        );
      }
      if (parsed == null) continue;
      if ((parsed.toUtc().millisecondsSinceEpoch - targetMs).abs() <= 10000) {
        return true;
      }
    }
    return false;
  }

  Future<StudySubmitResult> _submitSession(OfflineSessionModel session) async {
    final studyDateNoPad =
        session.studyDate ?? formatStudyDateNoPad(session.startAt);

    if (!session.serverStarted) {
      return _timerRepository.addStudySession(
        subjectTitle: session.subjectTitle,
        startAt: session.startAt,
        durationMs: session.studyMs,
        studyDateYmdNoPad: studyDateNoPad,
      );
    }

    final stopRes = await _timerRepository.stopStudyDetailed(
      subjectTitle: session.subjectTitle,
      subjectId: session.subjectId,
      startAt: session.startAt,
      stopAt: session.stopAt,
      studyMs: session.studyMs,
    );

    if (!stopRes.isPermanentRejection) {
      return stopRes;
    }

    // Check reload/info once before retrying via /study/add to prevent
    // duplicating a session that actually committed on the server.
    final reloadData =
        await _timerRepository.fetchReloadInfo(includeSubjects: false);
    if (reloadData == null) {
      return const StudySubmitResult.transientError(
        code: 'DEDUP_CHECK_FAILED',
        message: 'Could not verify server log before retry; will retry later.',
      );
    }
    if (_sessionAlreadyInDailyLog(reloadData, session)) {
      return const StudySubmitResult.success({'s': true, 'deduplicated': true});
    }

    return _timerRepository.addStudySession(
      subjectTitle: session.subjectTitle,
      startAt: session.startAt,
      durationMs: session.studyMs,
      studyDateYmdNoPad: studyDateNoPad,
    );
  }

  Future<SyncResult> syncAllPending({
    bool includeNeedsAttention = false,
    int? userId,
  }) {
    return _withSyncLock(() async {
      final allPending = await _withStorageLock(_readPendingUnlocked);
      final pending = allPending.where((s) => _matchesOwner(s, userId)).toList();
      if (pending.isEmpty) {
        return const SyncResult(totalSynced: 0, totalFailed: 0, remaining: 0);
      }

      int synced = 0;
      int failed = 0;
      bool hitAuthError = false;
      bool hitTransientError = false;
      String? lastErrorCode;
      String? lastErrorMessage;

      final Set<String> syncedIds = {};
      final Map<String, OfflineSessionModel> updatedById = {};

      for (final session in pending) {
        if (session.needsAttention && !includeNeedsAttention) {
          continue;
        }

        if (session.studyMs <= 0 ||
            session.subjectId <= 0 ||
            session.subjectTitle.trim().isEmpty) {
          failed++;
          lastErrorCode = 'INVALID_SESSION';
          lastErrorMessage =
              'Invalid session data (duration or subject missing).';
          updatedById[session.id] = session.copyWith(
            retryCount: session.retryCount + 1,
            needsAttention: true,
            errorCode: lastErrorCode,
            lastError: lastErrorMessage,
          );
          continue;
        }

        StudySubmitResult res;
        try {
          res = await _submitSession(session);
        } catch (e) {
          res = StudySubmitResult.transientError(message: e.toString());
        }

        if (res.succeeded) {
          synced++;
          syncedIds.add(session.id);
          onOnline?.call();
        } else if (res.isAuthError) {
          hitAuthError = true;
          lastErrorCode = res.errorCode;
          lastErrorMessage =
              res.errorMessage ?? 'Session expired. Please sign in again.';
          updatedById[session.id] = session.copyWith(
            needsAttention: false,
            errorCode: lastErrorCode,
            lastError: lastErrorMessage,
          );
          onAuthError?.call(lastErrorMessage);
          break;
        } else if (res.isTransientError) {
          failed++;
          hitTransientError = true;
          lastErrorCode = res.errorCode;
          lastErrorMessage =
              res.errorMessage ?? 'Network or server error. Will retry.';
          updatedById[session.id] = session.copyWith(
            retryCount: session.retryCount + 1,
            needsAttention: false,
            errorCode: lastErrorCode,
            lastError: lastErrorMessage,
          );
          onTransientError?.call(lastErrorMessage);
          break;
        } else {
          failed++;
          lastErrorCode = res.errorCode;
          lastErrorMessage = res.errorMessage ?? 'Server rejected session.';
          updatedById[session.id] = session.copyWith(
            retryCount: session.retryCount + 1,
            needsAttention: true,
            errorCode: lastErrorCode,
            lastError: lastErrorMessage,
          );
        }
      }

      // Merge updates against the latest queue so sessions enqueued while
      // syncing are never overwritten or lost.
      final counts = await _withStorageLock(() async {
        final latest = await _readPendingUnlocked();
        final merged = <OfflineSessionModel>[];
        for (final item in latest) {
          if (syncedIds.contains(item.id)) continue;
          merged.add(updatedById[item.id] ?? item);
        }
        await _writePendingUnlocked(merged);
        final visible = merged.where((s) => _matchesOwner(s, userId));
        final attention = visible.where((s) => s.needsAttention).length;
        return (remaining: visible.length, attention: attention);
      });

      return SyncResult(
        totalSynced: synced,
        totalFailed: failed,
        remaining: counts.remaining,
        needsAttentionCount: counts.attention,
        hitAuthError: hitAuthError,
        hitTransientError: hitTransientError,
        lastErrorCode: lastErrorCode,
        lastErrorMessage: lastErrorMessage,
      );
    });
  }

  Future<void> clearQueue() {
    return _withStorageLock(() async {
      final prefs = await _getPrefs();
      await prefs.remove(_storageKey);
    });
  }
}
