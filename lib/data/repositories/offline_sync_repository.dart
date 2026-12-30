import 'dart:async';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/offline_session_model.dart';
import 'timer_repository.dart';
import '../../core/localization/app_translation.dart';

class SyncResult {
  final int totalSynced;
  final int totalFailed;
  final int remaining;

  const SyncResult({
    required this.totalSynced,
    required this.totalFailed,
    required this.remaining,
  });
}

class OfflineSyncRepository {
  static const String _storageKey = 'desky_offline_study_sessions';
  final TimerRepository _timerRepository;
  final SharedPreferences? _prefs;
  Future<void> _queueLock = Future<void>.value();

  OfflineSyncRepository({
    required TimerRepository timerRepository,
    SharedPreferences? prefs,
  })  : _timerRepository = timerRepository,
        _prefs = prefs;

  Future<SharedPreferences> _getPrefs() async {
    return _prefs ?? await SharedPreferences.getInstance();
  }

  Future<T> _withLock<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    final prev = _queueLock;
    _queueLock = prev.then((_) async {
      try {
        completer.complete(await action());
      } catch (e, st) {
        completer.completeError(e, st);
      }
    });
    return completer.future;
  }

  Future<List<OfflineSessionModel>> _readPendingUnlocked() async {
    try {
      final prefs = await _getPrefs();
      final rawList = prefs.getStringList(_storageKey) ?? [];
      return rawList
          .map((item) =>
              OfflineSessionModel.fromJson(jsonDecode(item) as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _writePendingUnlocked(List<OfflineSessionModel> list) async {
    final prefs = await _getPrefs();
    final stringList = list.map((s) => jsonEncode(s.toJson())).toList();
    await prefs.setStringList(_storageKey, stringList);
  }

  Future<List<OfflineSessionModel>> getPendingSessions() {
    return _withLock(_readPendingUnlocked);
  }

  Future<void> enqueueSession({
    required int subjectId,
    required String subjectTitle,
    required DateTime startAt,
    required DateTime stopAt,
    required int studyMs,
  }) {
    return _withLock(() async {
      final currentList = await _readPendingUnlocked();
      final newSession = OfflineSessionModel(
        id: '${DateTime.now().microsecondsSinceEpoch}_$subjectId',
        subjectId: subjectId,
        subjectTitle: subjectTitle,
        startAt: startAt,
        stopAt: stopAt,
        studyMs: studyMs,
        createdAt: DateTime.now(),
      );
      await _writePendingUnlocked([...currentList, newSession]);
    });
  }

  Future<void> removeSession(String id) {
    return _withLock(() async {
      final currentList = await _readPendingUnlocked();
      final updated = currentList.where((s) => s.id != id).toList();
      await _writePendingUnlocked(updated);
    });
  }

  Future<SyncResult> syncAllPending() async {
    final pending = await _withLock(_readPendingUnlocked);
    if (pending.isEmpty) {
      return const SyncResult(totalSynced: 0, totalFailed: 0, remaining: 0);
    }

    int synced = 0;
    int failed = 0;
    final Set<String> syncedIds = {};
    final Map<String, OfflineSessionModel> failedById = {};

    for (final session in pending) {
      try {
        final res = await _timerRepository.stopStudy(
          subjectTitle: session.subjectTitle,
          subjectId: session.subjectId,
          startAt: session.startAt,
          stopAt: session.stopAt,
          studyMs: session.studyMs,
        );

        if (res != null) {
          synced++;
          syncedIds.add(session.id);
        } else {
          failed++;
          failedById[session.id] = session.copyWith(
            retryCount: session.retryCount + 1,
            lastError: trMsg('sync_server_rejected',
                fallback: 'Server rejected session'),
          );
        }
      } catch (e) {
        failed++;
        failedById[session.id] = session.copyWith(
          retryCount: session.retryCount + 1,
          lastError: e.toString(),
        );
      }
    }

    // Merge updates against the latest queue so sessions enqueued while
    // syncing are never overwritten or lost.
    final remainingCount = await _withLock(() async {
      final latest = await _readPendingUnlocked();
      final merged = <OfflineSessionModel>[];
      for (final item in latest) {
        if (syncedIds.contains(item.id)) continue;
        merged.add(failedById[item.id] ?? item);
      }
      await _writePendingUnlocked(merged);
      return merged.length;
    });

    return SyncResult(
      totalSynced: synced,
      totalFailed: failed,
      remaining: remainingCount,
    );
  }

  Future<void> clearQueue() {
    return _withLock(() async {
      final prefs = await _getPrefs();
      await prefs.remove(_storageKey);
    });
  }
}
