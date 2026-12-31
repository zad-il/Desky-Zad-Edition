import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../api/api_client.dart';
import '../constants/api_constants.dart';

enum ConnectionStatus { online, offline, sessionExpired }

class ConnectionState {
  final ConnectionStatus status;
  final DateTime? lastOnlineAt;
  final int serverClockOffsetMs;
  final bool isProbing;
  final String? lastError;

  const ConnectionState({
    this.status = ConnectionStatus.online,
    this.lastOnlineAt,
    this.serverClockOffsetMs = 0,
    this.isProbing = false,
    this.lastError,
  });

  bool get isOnline => status == ConnectionStatus.online;
  bool get isOffline => status == ConnectionStatus.offline;
  bool get isSessionExpired => status == ConnectionStatus.sessionExpired;

  ConnectionState copyWith({
    ConnectionStatus? status,
    DateTime? lastOnlineAt,
    int? serverClockOffsetMs,
    bool? isProbing,
    String? lastError,
    bool clearLastError = false,
  }) {
    return ConnectionState(
      status: status ?? this.status,
      lastOnlineAt: lastOnlineAt ?? this.lastOnlineAt,
      serverClockOffsetMs: serverClockOffsetMs ?? this.serverClockOffsetMs,
      isProbing: isProbing ?? this.isProbing,
      lastError: clearLastError ? null : (lastError ?? this.lastError),
    );
  }
}

class ConnectionController extends StateNotifier<ConnectionState> {
  ConnectionController({
    ApiClient? apiClient,
    List<Duration>? backoffSteps,
    bool isForeground = true,
  })  : _apiClient = apiClient ?? ApiClient.shared,
        _backoffSteps = backoffSteps ??
            const [
              Duration(seconds: 10),
              Duration(seconds: 20),
              Duration(seconds: 30),
            ],
        _isForeground = isForeground,
        super(const ConnectionState());

  final ApiClient _apiClient;
  final List<Duration> _backoffSteps;
  bool _isForeground;
  Timer? _probeTimer;
  int _backoffIndex = 0;

  void setForeground(bool foreground) {
    _isForeground = foreground;
    if (!foreground) {
      _cancelProbeTimer();
      return;
    }
    if (state.status == ConnectionStatus.offline && !state.isProbing) {
      _scheduleNextProbe();
    }
  }

  void reportOnline({int? serverTimeMs}) {
    if (!mounted) return;
    if (state.status == ConnectionStatus.sessionExpired) return;
    _cancelProbeTimer();
    _backoffIndex = 0;
    final now = DateTime.now();
    final offsetMs = serverTimeMs != null
        ? serverTimeMs - now.millisecondsSinceEpoch
        : state.serverClockOffsetMs;
    state = state.copyWith(
      status: ConnectionStatus.online,
      lastOnlineAt: now,
      serverClockOffsetMs: offsetMs,
      isProbing: false,
      clearLastError: true,
    );
  }

  void reportOffline([String? reason]) {
    if (!mounted) return;
    if (state.status == ConnectionStatus.sessionExpired) return;
    final message = (reason != null && reason.trim().isNotEmpty)
        ? reason.trim()
        : state.lastError;
    state = state.copyWith(
      status: ConnectionStatus.offline,
      lastError: message,
    );
    _scheduleNextProbe();
  }

  void reportSessionExpired([String? reason]) {
    if (!mounted) return;
    _cancelProbeTimer();
    _backoffIndex = 0;
    state = state.copyWith(
      status: ConnectionStatus.sessionExpired,
      isProbing: false,
      lastError: (reason != null && reason.trim().isNotEmpty)
          ? reason.trim()
          : 'Session expired. Please sign in again.',
    );
  }

  void resetAuthSession() {
    if (!mounted) return;
    _cancelProbeTimer();
    _backoffIndex = 0;
    state = state.copyWith(
      status: ConnectionStatus.online,
      lastOnlineAt: DateTime.now(),
      isProbing: false,
      clearLastError: true,
    );
  }

  void _cancelProbeTimer() {
    _probeTimer?.cancel();
    _probeTimer = null;
  }

  void _scheduleNextProbe() {
    if (!_isForeground || state.status != ConnectionStatus.offline) return;
    if (_probeTimer != null || state.isProbing) return;
    final step = _backoffSteps[
        _backoffIndex.clamp(0, _backoffSteps.length - 1).toInt()];
    if (_backoffIndex < _backoffSteps.length - 1) {
      _backoffIndex++;
    }
    _probeTimer = Timer(step, () {
      _probeTimer = null;
      probeNow();
    });
  }

  /// Lightweight reachability probe against `GET /time/`.
  Future<bool> probeNow() async {
    if (!mounted) return false;
    if (state.status == ConnectionStatus.sessionExpired) return false;
    if (state.isProbing) return state.isOnline;

    _cancelProbeTimer();
    state = state.copyWith(isProbing: true);

    try {
      final response = await _apiClient
          .get(
            ApiConstants.timeSync,
            options: Options(
              sendTimeout: const Duration(seconds: 5),
              receiveTimeout: const Duration(seconds: 5),
            ),
          )
          .timeout(const Duration(seconds: 5));

      if (!mounted) return false;
      final status = response.statusCode ?? 0;
      if (status == 401 || status == 403) {
        reportSessionExpired('Session expired (HTTP $status).');
        return false;
      }

      final data = response.data;
      if (status >= 200 && status < 300 && data is Map && data['s'] == true) {
        final rawTime = data['t'] ?? data['timestamp'];
        int? serverTimeMs;
        if (rawTime is num) {
          serverTimeMs = rawTime.toInt();
        } else if (rawTime is String) {
          serverTimeMs = int.tryParse(rawTime);
        }
        reportOnline(serverTimeMs: serverTimeMs);
        return true;
      }

      state = state.copyWith(
        status: ConnectionStatus.offline,
        isProbing: false,
        lastError: status >= 500
            ? 'Server temporarily unavailable (HTTP $status).'
            : 'Unable to reach YPT server.',
      );
      _scheduleNextProbe();
      return false;
    } on DioException catch (e) {
      if (!mounted) return false;
      final status = e.response?.statusCode;
      if (status == 401 || status == 403) {
        reportSessionExpired('Session expired (HTTP $status).');
        return false;
      }
      state = state.copyWith(
        status: ConnectionStatus.offline,
        isProbing: false,
        lastError: e.message ?? e.type.name,
      );
      _scheduleNextProbe();
      return false;
    } catch (e) {
      if (!mounted) return false;
      state = state.copyWith(
        status: ConnectionStatus.offline,
        isProbing: false,
        lastError: e.toString(),
      );
      _scheduleNextProbe();
      return false;
    }
  }

  @override
  void dispose() {
    _cancelProbeTimer();
    super.dispose();
  }
}

final connectionControllerProvider =
    StateNotifierProvider<ConnectionController, ConnectionState>((ref) {
  final controller = ConnectionController(apiClient: ApiClient.shared);
  ApiClient.shared.bindConnectionHooks(
    onOnline: controller.reportOnline,
    onOffline: controller.reportOffline,
    onSessionExpired: controller.reportSessionExpired,
  );
  ref.onDispose(ApiClient.shared.clearConnectionHooks);
  return controller;
});
