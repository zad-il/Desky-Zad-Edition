import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/network/connection_controller.dart';
import '../../data/models/offline_session_model.dart';
import '../../data/repositories/offline_sync_repository.dart';
import '../../data/repositories/timer_repository.dart';
import '../settings/settings_notifier.dart';

final offlineSyncRepositoryProvider = Provider<OfflineSyncRepository>((ref) {
  final connectionNotifier = ref.read(connectionControllerProvider.notifier);
  final prefs = ref.watch(sharedPreferencesProvider);
  return OfflineSyncRepository(
    timerRepository: TimerRepository(),
    prefs: prefs,
    onAuthError: connectionNotifier.reportSessionExpired,
    onTransientError: connectionNotifier.reportOffline,
    onOnline: () => connectionNotifier.reportOnline(),
  );
});

class OfflineSyncState {
  final List<OfflineSessionModel> pendingSessions;
  final bool isSyncing;
  final String? lastSyncMessage;
  final DateTime? lastSuccessfulSyncAt;

  const OfflineSyncState({
    this.pendingSessions = const [],
    this.isSyncing = false,
    this.lastSyncMessage,
    this.lastSuccessfulSyncAt,
  });

  int get pendingCount => pendingSessions.length;
  bool get hasPending => pendingSessions.isNotEmpty;
  int get needsAttentionCount =>
      pendingSessions.where((s) => s.needsAttention).length;
  bool get hasNeedsAttention => needsAttentionCount > 0;
  OfflineSessionModel? get firstAttentionSession {
    for (final session in pendingSessions) {
      if (session.needsAttention) return session;
    }
    return null;
  }

  OfflineSyncState copyWith({
    List<OfflineSessionModel>? pendingSessions,
    bool? isSyncing,
    String? lastSyncMessage,
    DateTime? lastSuccessfulSyncAt,
  }) {
    return OfflineSyncState(
      pendingSessions: pendingSessions ?? this.pendingSessions,
      isSyncing: isSyncing ?? this.isSyncing,
      lastSyncMessage: lastSyncMessage,
      lastSuccessfulSyncAt: lastSuccessfulSyncAt ?? this.lastSuccessfulSyncAt,
    );
  }
}

class OfflineSyncNotifier extends StateNotifier<OfflineSyncState> {
  final OfflineSyncRepository _repository;
  final ConnectionStatus Function()? _connectionStatusReader;
  Timer? _autoDrainTimer;
  bool _drainInFlight = false;

  OfflineSyncNotifier({
    required OfflineSyncRepository repository,
    Ref? ref,
    ConnectionStatus Function()? connectionStatusReader,
    Duration autoDrainInterval = const Duration(minutes: 1),
  })  : _repository = repository,
        _connectionStatusReader = connectionStatusReader ??
            (ref != null
                ? () => ref.read(connectionControllerProvider).status
                : null),
        super(const OfflineSyncState()) {
    loadPending();
    _autoDrainTimer =
        Timer.periodic(autoDrainInterval, (_) => _autoDrainPending());
  }

  bool get _canAutoDrain {
    final status = _connectionStatusReader?.call() ?? ConnectionStatus.online;
    return status == ConnectionStatus.online;
  }

  void handleConnectionStatusChange(
    ConnectionStatus? previous,
    ConnectionStatus next,
  ) {
    if (previous == ConnectionStatus.offline &&
        next == ConnectionStatus.online) {
      _autoDrainPending();
    }
  }

  /// Re-reads the queue and syncs eligible pending items. Runs even when an
  /// enqueue came directly from `TimerNotifier`.
  Future<void> _autoDrainPending() async {
    if (_drainInFlight || state.isSyncing || !_canAutoDrain) return;
    _drainInFlight = true;
    try {
      await loadPending();
      if (!mounted) return;
      final hasEligible = state.pendingSessions.any((s) => !s.needsAttention);
      if (hasEligible) {
        await _runSync(includeNeedsAttention: false);
      }
    } catch (_) {
      // Failed background attempts remain queued for the next tick/reconnect.
    } finally {
      _drainInFlight = false;
    }
  }

  @override
  void dispose() {
    _autoDrainTimer?.cancel();
    super.dispose();
  }

  Future<void> loadPending() async {
    final pending = await _repository.getPendingSessions();
    if (!mounted) return;
    state = state.copyWith(pendingSessions: pending);
  }

  Future<void> enqueueSession({
    required int subjectId,
    required String subjectTitle,
    required DateTime startAt,
    required DateTime stopAt,
    required int studyMs,
    bool serverStarted = false,
    String? studyDate,
  }) async {
    await _repository.enqueueSession(
      subjectId: subjectId,
      subjectTitle: subjectTitle,
      startAt: startAt,
      stopAt: stopAt,
      studyMs: studyMs,
      serverStarted: serverStarted,
      studyDate: studyDate,
    );
    await loadPending();
  }

  Future<void> discardSession(String id) async {
    await _repository.discardSession(id);
    await loadPending();
  }

  Future<void> discardAllNeedsAttention() async {
    await _repository.discardAllNeedsAttention();
    await loadPending();
  }

  Future<SyncResult> syncNow({bool includeNeedsAttention = false}) async {
    if (_drainInFlight || state.isSyncing) {
      return SyncResult(
        totalSynced: 0,
        totalFailed: 0,
        remaining: state.pendingCount,
        needsAttentionCount: state.needsAttentionCount,
      );
    }
    _drainInFlight = true;
    try {
      return await _runSync(includeNeedsAttention: includeNeedsAttention);
    } finally {
      _drainInFlight = false;
    }
  }

  Future<SyncResult> _runSync({required bool includeNeedsAttention}) async {
    state = state.copyWith(isSyncing: true);
    final result = await _repository.syncAllPending(
      includeNeedsAttention: includeNeedsAttention,
    );
    final pending = await _repository.getPendingSessions();
    if (!mounted) return result;

    String msg;
    if (result.hitAuthError) {
      msg = result.lastErrorMessage ??
          'Session expired. Sign in again to sync saved sessions.';
    } else if (result.totalSynced > 0 && result.totalFailed == 0) {
      final word = result.totalSynced == 1 ? 'session' : 'sessions';
      msg = result.remaining == 0
          ? '${result.totalSynced} $word synced successfully!'
          : '${result.totalSynced} $word synced; ${result.remaining} pending.';
    } else if (result.totalFailed > 0) {
      final detail = result.lastErrorMessage;
      final codeSuffix = (result.lastErrorCode != null &&
              result.lastErrorCode!.isNotEmpty &&
              !(detail?.contains(result.lastErrorCode!) ?? false))
          ? ' (${result.lastErrorCode})'
          : '';
      msg = detail != null && detail.isNotEmpty
          ? '${result.totalSynced} synced, ${result.totalFailed} failed: $detail$codeSuffix'
          : '${result.totalSynced} synced, ${result.totalFailed} failed.';
    } else if (result.remaining > 0 && result.needsAttentionCount > 0) {
      msg =
          '${result.needsAttentionCount} saved session(s) need attention before syncing.';
    } else {
      msg = 'No pending sessions.';
    }

    state = state.copyWith(
      pendingSessions: pending,
      isSyncing: false,
      lastSyncMessage: msg,
      lastSuccessfulSyncAt: result.totalSynced > 0 ? DateTime.now() : null,
    );

    return result;
  }
}

final offlineSyncNotifierProvider =
    StateNotifierProvider<OfflineSyncNotifier, OfflineSyncState>((ref) {
  final repo = ref.watch(offlineSyncRepositoryProvider);
  final notifier = OfflineSyncNotifier(repository: repo, ref: ref);
  ref.listen<ConnectionStatus>(
    connectionControllerProvider.select((s) => s.status),
    (prev, next) => notifier.handleConnectionStatusChange(prev, next),
  );
  return notifier;
});
