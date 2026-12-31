import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/api/api_client.dart';
import '../../core/constants/api_constants.dart';
import '../models/subject_model.dart';
import '../../core/localization/app_translation.dart';

final subjectRepositoryProvider = Provider<SubjectRepository>((ref) {
  return SubjectRepository();
});

class SubjectFetchResult {
  final List<SubjectModel> subjects;
  final int todayTotalMs;
  final int todayRestMs;
  final bool fromCache;

  const SubjectFetchResult({
    required this.subjects,
    required this.todayTotalMs,
    this.todayRestMs = 0,
    this.fromCache = false,
  });
}

class SubjectRepository {
  final ApiClient _apiClient;
  static const String keyCachedSubjects = 'cached_subjects_data';

  SubjectRepository({ApiClient? apiClient})
      : _apiClient = apiClient ?? ApiClient.shared;

  Future<void> cacheSubjects(List<SubjectModel> subjects) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonList = subjects.map((s) => s.toJson()).toList();
      await prefs.setString(keyCachedSubjects, jsonEncode(jsonList));
    } catch (_) {}
  }

  Future<List<SubjectModel>> getCachedSubjects() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(keyCachedSubjects);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          return decoded
              .whereType<Map>()
              .map((m) => SubjectModel.fromJson(Map<String, dynamic>.from(m)))
              .where((s) => !s.isDeleted)
              .toList();
        }
      }
    } catch (_) {}
    return [];
  }

  static Future<void> saveSubjectsFromRawData(dynamic data) async {
    if (data is! Map) return;
    final rawList = data['ss'] ?? (data['p'] is Map ? data['p']['ss'] : null);
    if (rawList is List && rawList.isNotEmpty) {
      try {
        final subjects = rawList
            .whereType<Map>()
            .map((m) => SubjectModel.fromJson(Map<String, dynamic>.from(m)))
            .where((s) => !s.isDeleted)
            .toList();
        if (subjects.isNotEmpty) {
          final repo = SubjectRepository();
          await repo.cacheSubjects(subjects);
        }
      } catch (_) {}
    }
  }

  Future<SubjectModel> createSubject({
    required String title,
    required int colorInt,
  }) async {
    final response = await _apiClient.post(
      ApiConstants.subjectCreate,
      data: {
        'title': title,
        'color': colorInt,
      },
    );

    final raw = response.data;
    final data = raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
    if (data['s'] != true) {
      throw Exception(data['m'] ?? trMsg('subject_create_failed', fallback: 'Falha ao criar matéria'));
    }

    final rawSb = data['sb'] ?? data['subject'];
    final sb = rawSb is Map ? Map<String, dynamic>.from(rawSb) : null;
    final created =
        sb != null ? SubjectModel.fromJson(sb) : SubjectModel.fromJson(data);

    try {
      final cached = await getCachedSubjects();
      final updated = [...cached.where((s) => s.id != created.id), created];
      await cacheSubjects(updated);
    } catch (_) {}

    return created;
  }

  Future<SubjectFetchResult> fetchSubjectsData({
    String language = ApiConstants.defaultLanguage,
    String timezone = ApiConstants.defaultTimezone,
    int version = ApiConstants.defaultVersion,
  }) async {
    try {
      final response = await _apiClient.post(
        ApiConstants.reloadInfo,
        data: {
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
        },
      );
      final raw = response.data;
      if (raw is Map) {
        final data = Map<String, dynamic>.from(raw);
        final result = _parseSplashData(data);
        if (result.subjects.isNotEmpty) {
          await cacheSubjects(result.subjects);
          return result;
        }
      }
    } catch (_) {}

    try {
      final response = await _apiClient.post(
        ApiConstants.splashLogin,
        data: {
          'version': version,
          'pushToken': '',
          'timezone': timezone,
          'deviceType': ApiConstants.defaultDeviceType,
          'osVersion': 10,
          'deviceModel': ApiConstants.defaultDeviceModel,
          'pv': 24,
          'language': language,
        },
      );
      final raw = response.data;
      if (raw is Map) {
        final data = Map<String, dynamic>.from(raw);
        final result = _parseSplashData(data);
        if (result.subjects.isNotEmpty) {
          await cacheSubjects(result.subjects);
          return result;
        } else {
          final cached = await getCachedSubjects();
          if (cached.isNotEmpty) {
            final dl = data['dl'] is Map
                ? Map<String, dynamic>.from(data['dl'] as Map)
                : null;
            final merged = _applyTimesToSubjects(cached, dl);
            return SubjectFetchResult(
              subjects: merged,
              todayTotalMs: result.todayTotalMs,
              todayRestMs: result.todayRestMs,
            );
          }
        }
      }
    } catch (_) {}

    final cached = await getCachedSubjects();
    if (cached.isNotEmpty) {
      return SubjectFetchResult(
        subjects: cached,
        todayTotalMs: 0,
        todayRestMs: 0,
        fromCache: true,
      );
    }

    return const SubjectFetchResult(
      subjects: [],
      todayTotalMs: 0,
      todayRestMs: 0,
      fromCache: true,
    );
  }

  Future<List<SubjectModel>> fetchSubjects() async {
    final result = await fetchSubjectsData();
    return result.subjects;
  }

  /// Aggregates daily study time per subject without double-counting when
  /// the payload reports the same subject in both `dl['ls']` (session logs)
  /// and `dl['ss']` (per-subject summaries). Session logs take precedence.
  int _subjectMsFromDailyLog(
    SubjectModel subject, {
    required Map<int, int> lsById,
    required Map<String, int> lsByName,
    required Map<int, int> ssById,
    required Map<String, int> ssByName,
  }) {
    return lsById[subject.id] ??
        lsByName[subject.title] ??
        ssById[subject.id] ??
        ssByName[subject.title] ??
        0;
  }

  ({
    Map<int, int> lsById,
    Map<String, int> lsByName,
    Map<int, int> ssById,
    Map<String, int> ssByName,
  }) _collectDailySubjectTimes(Map<String, dynamic> dl) {
    final lsById = <int, int>{};
    final lsByName = <String, int>{};
    final ssById = <int, int>{};
    final ssByName = <String, int>{};

    if (dl['ls'] is List) {
      for (final item in dl['ls']) {
        if (item is Map) {
          final name = item['sb'] is String ? item['sb'] as String : '';
          final rawId = item['id'] ?? item['subjectId'];
          final id = rawId is num ? rawId.toInt() : null;
          final rawMs = item['sm'];
          final ms = rawMs is num ? rawMs.toInt() : 0;
          if (name.isNotEmpty) lsByName[name] = (lsByName[name] ?? 0) + ms;
          if (id != null) lsById[id] = (lsById[id] ?? 0) + ms;
        }
      }
    }

    if (dl['ss'] is List) {
      for (final item in dl['ss']) {
        if (item is Map) {
          final rawId = item['id'];
          final id = rawId is num ? rawId.toInt() : null;
          final name = item['tt'] is String ? item['tt'] as String : '';
          final rawMs = item['sm'];
          final ms = rawMs is num ? rawMs.toInt() : 0;
          if (id != null) ssById[id] = (ssById[id] ?? 0) + ms;
          if (name.isNotEmpty) ssByName[name] = (ssByName[name] ?? 0) + ms;
        }
      }
    }

    return (
      lsById: lsById,
      lsByName: lsByName,
      ssById: ssById,
      ssByName: ssByName,
    );
  }

  List<SubjectModel> _applyTimesToSubjects(List<SubjectModel> subjects, Map<String, dynamic>? dl) {
    if (dl == null) return subjects;
    final times = _collectDailySubjectTimes(dl);

    return subjects.map((s) {
      final ms = _subjectMsFromDailyLog(
        s,
        lsById: times.lsById,
        lsByName: times.lsByName,
        ssById: times.ssById,
        ssByName: times.ssByName,
      );
      return s.copyWith(studyMs: ms);
    }).toList();
  }

  static int _asInt(dynamic value) {
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim()) ?? 0;
    return 0;
  }

  SubjectFetchResult _parseSplashData(Map<String, dynamic> data) {
    final rawList = data['ss'] ?? (data['p'] is Map ? data['p']['ss'] : null);
    final dl = data['dl'] is Map ? Map<String, dynamic>.from(data['dl'] as Map) : null;

    int todayTotalMs = 0;
    int todayRestMs = 0;
    if (dl != null) {
      final hasSm = dl['sm'] != null;
      final hasAd = dl['ad'] != null;
      if (hasSm || hasAd) {
        todayTotalMs = _asInt(dl['sm']) + _asInt(dl['ad']);
      } else if (dl['tp'] is num) {
        todayTotalMs = (dl['tp'] as num).toInt();
      }
      final rm = dl['rm'] ?? dl['rt'] ?? dl['rest'] ?? dl['restMs'] ?? dl['rest_ms'];
      if (rm is num) {
        final rmInt = rm.toInt();
        todayRestMs = (rmInt > 0 && rmInt < 500000000) ? rmInt * 1000 : rmInt;
      }
    }

    final times = dl != null ? _collectDailySubjectTimes(dl) : null;

    List<SubjectModel> subjects = [];
    if (rawList != null && rawList is List) {
      subjects = rawList
          .whereType<Map>()
          .map((item) {
            final model = SubjectModel.fromJson(Map<String, dynamic>.from(item));
            final ms = times == null
                ? 0
                : _subjectMsFromDailyLog(
                    model,
                    lsById: times.lsById,
                    lsByName: times.lsByName,
                    ssById: times.ssById,
                    ssByName: times.ssByName,
                  );
            return model.copyWith(studyMs: ms);
          })
          .where((s) => !s.isDeleted)
          .toList();
    }

    if (todayTotalMs == 0 && subjects.isNotEmpty) {
      todayTotalMs = subjects.fold<int>(0, (sum, s) => sum + s.studyMs);
    }

    return SubjectFetchResult(
      subjects: subjects,
      todayTotalMs: todayTotalMs,
      todayRestMs: todayRestMs,
    );
  }

  Future<bool> deleteSubject(int subjectId) async {
    try {
      final response = await _apiClient.post(
        '/user/subject/hard-delete',
        data: {'id': subjectId},
      );
      final data = response.data;
      return data is Map<String, dynamic> && data['s'] == true;
    } catch (_) {}
    return false;
  }

  Future<bool> updateSubject(SubjectModel subject) async {
    try {
      final response = await _apiClient.post(
        '/user/subject/edit',
        data: {
          'id': subject.id,
          'title': subject.title,
          'color': subject.colorInt,
          'is_archived': subject.isArchived,
        },
      );
      final data = response.data;
      return data is Map<String, dynamic> && data['s'] == true;
    } catch (_) {}
    return false;
  }

  Future<bool> archiveSubject(int subjectId, bool isArchived) async {
    try {
      final response = await _apiClient.post(
        '/user/subject/archive/change',
        data: {
          'id': subjectId,
          'is_archived': isArchived,
          'new': true,
        },
      );
      final data = response.data;
      return data is Map<String, dynamic> && data['s'] == true;
    } catch (_) {}
    return false;
  }

  Future<bool> reorderSubjects(List<int> subjectIds) async {
    try {
      final orders = [
        for (int i = 0; i < subjectIds.length; i++)
          {'id': subjectIds[i], 'order': i + 1}
      ];
      final response = await _apiClient.post(
        '/user/subject/orders',
        data: {'orders': orders},
      );
      final data = response.data;
      return data is Map<String, dynamic> && data['s'] == true;
    } catch (_) {}
    return false;
  }
}

