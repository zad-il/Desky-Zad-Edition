import 'dart:io';

import 'package:dio/dio.dart';
import '../../core/api/api_client.dart';
import '../../core/constants/api_constants.dart';
import '../../core/utils/study_date_helper.dart';
import '../../core/utils/study_day_helper.dart';

class StudySubmitResult {
  final bool succeeded;
  final bool isAuthError;
  final bool isTransientError;
  final bool isPermanentRejection;
  final String? errorCode;
  final String? errorMessage;
  final Map<String, dynamic>? data;

  const StudySubmitResult({
    required this.succeeded,
    this.isAuthError = false,
    this.isTransientError = false,
    this.isPermanentRejection = false,
    this.errorCode,
    this.errorMessage,
    this.data,
  });

  const StudySubmitResult.success(Map<String, dynamic> data)
      : this(succeeded: true, data: data);

  const StudySubmitResult.authError({String? code, String? message})
      : this(
          succeeded: false,
          isAuthError: true,
          errorCode: code,
          errorMessage: message ?? 'Session expired. Please sign in again.',
        );

  const StudySubmitResult.transientError({String? code, String? message})
      : this(
          succeeded: false,
          isTransientError: true,
          errorCode: code,
          errorMessage: message ?? 'Network or server error. Will retry.',
        );

  const StudySubmitResult.permanentRejection({String? code, String? message})
      : this(
          succeeded: false,
          isPermanentRejection: true,
          errorCode: code,
          errorMessage: message ?? 'Server rejected session.',
        );
}

class TimerRepository {
  final ApiClient _apiClient;

  TimerRepository({ApiClient? apiClient})
      : _apiClient = apiClient ?? ApiClient.shared;

  static bool _looksLikeAuthMessage(String? msg) {
    if (msg == null || msg.isEmpty) return false;
    final lower = msg.toLowerCase();
    final mentionsToken = lower.contains('jwt') ||
        lower.contains('token') ||
        lower.contains('session');
    final mentionsFailure = lower.contains('expir') ||
        lower.contains('invalid') ||
        lower.contains('unauthoriz');
    return mentionsToken && mentionsFailure;
  }

  StudySubmitResult _classifyResponse(Response<dynamic> response) {
    final status = response.statusCode ?? 0;
    final raw = response.data;
    final map = raw is Map ? Map<String, dynamic>.from(raw) : null;
    final code = map?['c']?.toString().trim();
    final msg = (map?['m'] ?? map?['message'])?.toString().trim();

    if (status == 401 || status == 403) {
      return StudySubmitResult.authError(
        code: (code != null && code.isNotEmpty) ? code : '$status',
        message: (msg != null && msg.isNotEmpty)
            ? msg
            : 'Session expired (HTTP $status).',
      );
    }

    if (status == 408 || status == 429 || status >= 500) {
      return StudySubmitResult.transientError(
        code: (code != null && code.isNotEmpty) ? code : '$status',
        message: (msg != null && msg.isNotEmpty)
            ? msg
            : 'Server error (HTTP $status).',
      );
    }

    if (map != null && map['s'] == true) {
      return StudySubmitResult.success(map);
    }

    if (map != null) {
      if (_looksLikeAuthMessage(msg)) {
        return StudySubmitResult.authError(
          code: (code != null && code.isNotEmpty) ? code : '$status',
          message: msg,
        );
      }
      final fallbackMsg = (code != null && code.isNotEmpty)
          ? 'Server rejected session (code $code).'
          : 'Server rejected session.';
      return StudySubmitResult.permanentRejection(
        code: (code != null && code.isNotEmpty) ? code : null,
        message: (msg != null && msg.isNotEmpty) ? msg : fallbackMsg,
      );
    }

    if (status >= 200 && status < 300) {
      return const StudySubmitResult.transientError(
        code: 'INVALID_RESPONSE',
        message: 'Unexpected server response.',
      );
    }

    return StudySubmitResult.permanentRejection(
      code: status > 0 ? '$status' : null,
      message: status > 0
          ? 'Server rejected session (HTTP $status).'
          : 'Server rejected session.',
    );
  }

  StudySubmitResult _classifyDioException(DioException e) {
    final status = e.response?.statusCode;
    if (status == 401 || status == 403) {
      return StudySubmitResult.authError(
        code: '$status',
        message: 'Session expired (HTTP $status).',
      );
    }
    if (status != null && status >= 400 && status < 500 && status != 408 && status != 429) {
      final raw = e.response?.data;
      final map = raw is Map ? Map<String, dynamic>.from(raw) : null;
      final code = map?['c']?.toString().trim();
      final msg = (map?['m'] ?? map?['message'])?.toString().trim();
      return StudySubmitResult.permanentRejection(
        code: (code != null && code.isNotEmpty) ? code : '$status',
        message: (msg != null && msg.isNotEmpty)
            ? msg
            : 'Server rejected session (HTTP $status).',
      );
    }
    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.sendTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.connectionError ||
        e.error is SocketException ||
        (status != null && (status >= 500 || status == 408 || status == 429))) {
      return StudySubmitResult.transientError(
        code: status != null ? '$status' : e.type.name,
        message: e.message ?? 'Network or server error.',
      );
    }
    return StudySubmitResult.transientError(
      code: e.type.name,
      message: e.message ?? 'Network error.',
    );
  }

  Future<bool> startStudy({
    required String subjectTitle,
    required int subjectId,
    required DateTime startAt,
    int? taskId,
  }) async {
    final response = await _apiClient.post(
      ApiConstants.studyStart,
      data: {
        'subject': subjectTitle,
        'subject_id': subjectId,
        'deviceModel': ApiConstants.defaultDeviceModel,
        'taskId': taskId,
      },
    );

    final status = response.statusCode ?? 0;
    if (status == 401 || status == 403) return false;
    final raw = response.data;
    if (raw is Map) {
      return raw['s'] == true;
    }
    return false;
  }

  Future<StudySubmitResult> stopStudyDetailed({
    required String subjectTitle,
    required int subjectId,
    required DateTime stopAt,
    required int studyMs,
    required DateTime startAt,
  }) async {
    try {
      final response = await _apiClient.post(
        ApiConstants.studyStop,
        data: {
          'subject': subjectTitle,
          'subject_id': subjectId,
          'startedAt': startAt.millisecondsSinceEpoch,
          'study_ms': studyMs,
          'deviceModel': ApiConstants.defaultDeviceModel,
        },
      );
      return _classifyResponse(response);
    } on DioException catch (e) {
      return _classifyDioException(e);
    } catch (e) {
      return StudySubmitResult.transientError(message: e.toString());
    }
  }

  Future<Map<String, dynamic>?> stopStudy({
    required String subjectTitle,
    required int subjectId,
    required DateTime stopAt,
    required int studyMs,
    required DateTime startAt,
  }) async {
    final result = await stopStudyDetailed(
      subjectTitle: subjectTitle,
      subjectId: subjectId,
      stopAt: stopAt,
      studyMs: studyMs,
      startAt: startAt,
    );
    return result.succeeded ? result.data : null;
  }

  /// Submits a retroactive/offline study session via `POST /study/add`.
  Future<StudySubmitResult> addStudySession({
    required String subjectTitle,
    required DateTime startAt,
    required int durationMs,
    required String studyDateYmdNoPad,
  }) async {
    try {
      final response = await _apiClient.post(
        ApiConstants.studyAdd,
        data: {
          'sb': subjectTitle,
          'date': studyDateYmdNoPad,
          'ms': durationMs,
          'stm': startAt.millisecondsSinceEpoch,
          'addVersion': false,
        },
      );
      return _classifyResponse(response);
    } on DioException catch (e) {
      return _classifyDioException(e);
    } catch (e) {
      return StudySubmitResult.transientError(message: e.toString());
    }
  }

  Future<Map<String, dynamic>?> fetchReloadInfo({
    bool includeSubjects = false,
    String language = ApiConstants.defaultLanguage,
    String timezone = ApiConstants.defaultTimezone,
    int version = ApiConstants.defaultVersion,
  }) async {
    try {
      final response = await _apiClient.post(
        ApiConstants.reloadInfo,
        data: includeSubjects
            ? {
                'pv': 0,
                'version': version,
                'language': language,
                'timezone': timezone,
                'deviceModel': ApiConstants.defaultDeviceModel,
                'cd': {
                  'su': null,
                  'sbu': null,
                  'cu': null,
                  'eu': null,
                  'du': null,
                  'tu': null,
                },
              }
            : {
                'pv': 0,
                'cd': <String, dynamic>{},
              },
      );
      final raw = response.data;
      if (raw is Map && raw['s'] == true) {
        return Map<String, dynamic>.from(raw);
      }
    } catch (_) {}
    return null;
  }

  Future<bool> recordRest({
    required DateTime startAt,
    required DateTime stopAt,
    required int restMs,
    String deviceModel = ApiConstants.defaultDeviceModel,
  }) async {
    try {
      final response = await _apiClient.post(
        ApiConstants.studyBreak,
        data: {
          'startedAt': startAt.millisecondsSinceEpoch,
          'stopAt': stopAt.millisecondsSinceEpoch,
          'rest_ms': restMs,
          'deviceModel': deviceModel,
        },
      );
      final data = response.data;
      return data is Map<String, dynamic> && data['s'] == true;
    } catch (_) {
      return false;
    }
  }

  Future<Map<String, dynamic>?> fetchDailyLog(
    DateTime date, {
    Duration? gmtOffset,
    int resetHour = StudyDayHelper.defaultResetHour,
  }) async {
    try {
      final dateStr = gmtOffset == null
          ? StudyDateHelper.getStudyDateString(date, resetHour)
          : StudyDayHelper.studyDateYmd(
              date,
              gmtOffset: gmtOffset,
              resetHour: resetHour,
            );
      final response = await _apiClient.get('/logs/day?date=$dateStr');
      final data = response.data;
      if (data is Map<String, dynamic> && data['s'] == true) {
        return data;
      }
    } catch (_) {}
    return null;
  }

  /// Reads the server clock.
  ///
  /// The live endpoint answers `{"s": true, "t": 1795226620479}`: the
  /// timestamp travels under the compact key `t`, not `timestamp`, so the
  /// previous implementation silently always fell back to the local clock.
  Future<DateTime> syncTime() async {
    try {
      final response = await _apiClient.get(ApiConstants.timeSync);
      final data = response.data;
      if (data is Map<String, dynamic>) {
        final raw = data['t'] ?? data['timestamp'];
        if (raw is num) {
          return DateTime.fromMillisecondsSinceEpoch(raw.toInt());
        }
        if (raw is String) {
          final parsed = int.tryParse(raw);
          if (parsed != null) {
            return DateTime.fromMillisecondsSinceEpoch(parsed);
          }
        }
      }
    } catch (_) {}
    return DateTime.now();
  }
}
