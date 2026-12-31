import 'dart:math' as math;
import '../../core/cdn/cdn_resolver.dart';
import '../../core/utils/json_utils.dart';
import '../../core/utils/study_day_helper.dart';

class GroupMemberModel {
  final int userId;
  final String name;
  final int studiconId;
  final bool isStudying;
  final bool isPaused;
  final int studyMs;
  final int? sessionStartMs;

  /// When the current session started, parsed from `dl.st` (ISO with UTC
  /// offset). Null when the API does not report a start or the value is not a
  /// valid timestamp, in which case callers must keep a static display.
  final DateTime? sessionStartedAt;
  final bool hasCustomAvatar;
  final String? currentSubject;
  final int? subjectColor;

  const GroupMemberModel({
    required this.userId,
    required this.name,
    required this.studiconId,
    required this.isStudying,
    this.isPaused = false,
    required this.studyMs,
    this.sessionStartMs,
    this.sessionStartedAt,
    required this.hasCustomAvatar,
    this.currentSubject,
    this.subjectColor,
  });

  /// Total study time including live elapsed time for an actively studying
  /// member with a parseable session start timestamp.
  int effectiveStudyMs(DateTime now) {
    if (isStudying && !isPaused && sessionStartedAt != null) {
      return studyMs +
          math.max(0, now.difference(sessionStartedAt!).inMilliseconds);
    }
    return studyMs;
  }

  String get avatarUrl => CdnResolver.userAvatarUrl(
        userId: userId,
        hasCustomAvatar: hasCustomAvatar,
        studiconId: studiconId,
        isStudying: isStudying,
        isPaused: isPaused,
        studyMs: studyMs,
      );

  factory GroupMemberModel.fromJson(Map<String, dynamic> json) {
    final dl = json['dl'] is Map
        ? Map<String, dynamic>.from(json['dl'] as Map)
        : null;
    final isStudying = safeBool(dl?['is'] ?? json['isStudying'] ?? json['is']);
    final isPaused = safeBool(dl?['ia'] ?? dl?['ip'] ?? json['isPaused'] ?? json['ia'] ?? json['ip']);

    final studiconCandidates = [
      json['sd'],
      json['csd'],
      json['ssd'],
      json['si'],
      json['studiconID'],
      json['studiconId'],
      json['pv'],
      if (json['sm'] != null && json['st'] != null) json['st'],
    ];
    int studiconId = -1;
    for (final candidate in studiconCandidates) {
      if (candidate == null) continue;
      final parsed = safeInt(candidate, -1);
      if (parsed > 0) {
        studiconId = parsed;
        break;
      }
    }

    int studyMs;
    if (dl != null &&
        (dl['sm'] != null || dl['ad'] != null || dl['tp'] != null)) {
      studyMs = (dl['sm'] != null || dl['ad'] != null)
          ? safeInt(dl['sm'], 0) + safeInt(dl['ad'], 0)
          : safeInt(dl['tp'], 0);
    } else if (json['studyMs'] != null ||
        json['sm'] != null ||
        json['totalMs'] != null) {
      studyMs = safeInt(json['studyMs'] ?? json['sm'] ?? json['totalMs'], 0);
    } else if (json['tm'] != null) {
      studyMs = safeInt(json['tm'], 0);
    } else if (json['st'] != null) {
      final rawSt = safeInt(json['st'], 0);
      studyMs = (rawSt > 0 && rawSt < 500000000) ? rawSt * 1000 : rawSt;
    } else {
      studyMs = safeInt(
        json['tp'] ??
            json['time'] ??
            json['totalTime'] ??
            json['cnt'] ??
            json['duration'],
        0,
      );
    }

    final sessionStart = dl?['ss'] != null ? safeInt(dl?['ss']) : null;

    // `dl.st` is an ISO timestamp with a UTC offset (verified against the live
    // API); offset-less values are parsed as UTC rather than local time.
    final rawSessionStart = dl?['st'];
    final sessionStartedAt =
        rawSessionStart is String && rawSessionStart.trim().isNotEmpty
            ? StudyDayHelper.parseInstant(
                rawSessionStart.trim(),
                gmtOffset: Duration.zero,
              )
            : null;

    return GroupMemberModel(
      userId: safeInt(json['ud'] ?? json['userId'] ?? json['id']),
      name: safeString(json['n'] ?? json['name'] ?? json['nickname'], 'Member').trim(),
      studiconId: studiconId,
      isStudying: isStudying,
      isPaused: isPaused,
      studyMs: studyMs,
      sessionStartMs: sessionStart,
      sessionStartedAt: sessionStartedAt,
      hasCustomAvatar: safeBool(json['hasCustomAvatar'] ?? json['isCustomAvatar']),
      currentSubject: dl?['sn'] != null || dl?['sb'] != null
          ? safeString(dl?['sn'] ?? dl?['sb'])
          : null,
      subjectColor: dl?['co'] != null ? safeInt(dl?['co']) : null,
    );
  }
}
