import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../features/auth/auth_notifier.dart';
import '../../features/timer/offline_sync_notifier.dart';
import '../../features/timer/timer_notifier.dart';
import 'connection_controller.dart';

/// Monotonic counter bumped whenever the coordinator completes a global
/// freshness pass so active views (`My groups`, `Group Detail`, `Calendar`)
/// know to silently refresh.
final appFreshnessTickProvider = StateProvider<int>((ref) => 0);

class AppFreshnessCoordinator {
  AppFreshnessCoordinator({
    required bool Function() isAuthenticated,
    required ConnectionStatus Function() getConnectionStatus,
    required Future<bool> Function() probeNow,
    required int Function() getPendingCount,
    required Future<void> Function() drainSync,
    required Future<void> Function() reconcileTimer,
    required Future<void> Function() loadTimerSubjects,
    required void Function() bumpTick,
    this.debounce = const Duration(seconds: 2),
  })  : _isAuthenticated = isAuthenticated,
        _getConnectionStatus = getConnectionStatus,
        _probeNow = probeNow,
        _getPendingCount = getPendingCount,
        _drainSync = drainSync,
        _reconcileTimer = reconcileTimer,
        _loadTimerSubjects = loadTimerSubjects,
        _bumpTick = bumpTick;

  final bool Function() _isAuthenticated;
  final ConnectionStatus Function() _getConnectionStatus;
  final Future<bool> Function() _probeNow;
  final int Function() _getPendingCount;
  final Future<void> Function() _drainSync;
  final Future<void> Function() _reconcileTimer;
  final Future<void> Function() _loadTimerSubjects;
  final void Function() _bumpTick;
  final Duration debounce;

  bool _inFlight = false;
  DateTime? _lastCompletedAt;

  /// Ordered freshness pass:
  /// 1. Bail out if unauthenticated or `sessionExpired`.
  /// 2. If `offline`, probe `/time/` first.
  /// 3. Drain pending offline sessions before reading server totals.
  /// 4. Reconcile timer state (and reload subjects on reconnect).
  /// 5. Bump [appFreshnessTickProvider] so active tabs refresh.
  Future<bool> refreshAll({required bool triggeredByReconnect}) async {
    if (_inFlight) return false;
    if (!triggeredByReconnect &&
        _lastCompletedAt != null &&
        DateTime.now().difference(_lastCompletedAt!) < debounce) {
      return false;
    }
    if (!_isAuthenticated()) return false;
    if (_getConnectionStatus() == ConnectionStatus.sessionExpired) {
      return false;
    }

    _inFlight = true;
    try {
      if (_getConnectionStatus() == ConnectionStatus.offline) {
        final recovered = await _probeNow();
        if (!recovered ||
            _getConnectionStatus() != ConnectionStatus.online) {
          return false;
        }
      }

      if (_getPendingCount() > 0) {
        await _drainSync();
        if (_getConnectionStatus() != ConnectionStatus.online) {
          return false;
        }
      }

      await _reconcileTimer();
      if (_getPendingCount() > 0 &&
          _getConnectionStatus() == ConnectionStatus.online) {
        await _drainSync();
        if (_getConnectionStatus() != ConnectionStatus.online) {
          return false;
        }
      }
      if (triggeredByReconnect) {
        await _loadTimerSubjects();
      }
      if (_getConnectionStatus() == ConnectionStatus.online) {
        _bumpTick();
        _lastCompletedAt = DateTime.now();
        return true;
      }
      return false;
    } catch (_) {
      return false;
    } finally {
      _inFlight = false;
    }
  }
}

final appFreshnessCoordinatorProvider =
    Provider<AppFreshnessCoordinator>((ref) {
  return AppFreshnessCoordinator(
    isAuthenticated: () => ref.read(authStateProvider).isAuthenticated,
    getConnectionStatus: () => ref.read(connectionControllerProvider).status,
    probeNow: () => ref.read(connectionControllerProvider.notifier).probeNow(),
    getPendingCount: () => ref.read(offlineSyncNotifierProvider).pendingCount,
    drainSync: () => ref.read(offlineSyncNotifierProvider.notifier).syncNow(),
    reconcileTimer: () =>
        ref.read(timerNotifierProvider.notifier).reconcileWithServer(),
    loadTimerSubjects: () =>
        ref.read(timerNotifierProvider.notifier).loadSubjects(),
    bumpTick: () =>
        ref.read(appFreshnessTickProvider.notifier).state += 1,
  );
});
