import '../../core/api/api_client.dart';
import '../../core/constants/api_constants.dart';
import '../../core/utils/study_date_helper.dart';
import '../../core/utils/study_day_helper.dart';
import '../models/group_member_model.dart';
import '../../core/localization/app_translation.dart';

typedef GroupListResult = ({
  List<GroupMemberModel> items,
  bool succeeded,
  bool isAuthError,
});

class GroupRepository {
  final ApiClient _apiClient;

  GroupRepository({ApiClient? apiClient})
      : _apiClient = apiClient ?? ApiClient.shared;

  /// Member list out of either response shape the group endpoints return.
  List<GroupMemberModel> _membersFrom(Object? data) {
    final Object? list;
    if (data is Map) {
      list = data['ms'] ?? data['members'];
    } else if (data is List) {
      list = data;
    } else {
      list = null;
    }
    if (list is! List) return const <GroupMemberModel>[];
    return list
        .whereType<Map>()
        .map((m) => GroupMemberModel.fromJson(Map<String, dynamic>.from(m)))
        .toList();
  }

  /// Runs one request and returns a typed result so callers can distinguish a
  /// genuine empty list from a network/auth failure.
  Future<GroupListResult> _loadMembersResultFrom(String path) async {
    try {
      final response = await _apiClient.get(path);
      final status = response.statusCode ?? 0;
      if (status == 401 || status == 403) {
        return (
          items: const <GroupMemberModel>[],
          succeeded: false,
          isAuthError: true,
        );
      }
      final data = response.data;
      final isExplicitFailure = data is Map && data['s'] == false;
      if (status >= 200 && status < 300 && !isExplicitFailure) {
        if (data is List ||
            (data is Map &&
                (data['s'] == true ||
                    data.containsKey('ms') ||
                    data.containsKey('members')))) {
          return (
            items: _membersFrom(data),
            succeeded: true,
            isAuthError: false,
          );
        }
      }
      return (
        items: const <GroupMemberModel>[],
        succeeded: false,
        isAuthError: false,
      );
    } catch (_) {
      return (
        items: const <GroupMemberModel>[],
        succeeded: false,
        isAuthError: false,
      );
    }
  }

  GroupListResult _mergeRacedResults(
    List<GroupListResult> results, {
    bool sortDescending = false,
  }) {
    for (final result in results) {
      if (result.items.isNotEmpty) {
        final items = List<GroupMemberModel>.from(result.items);
        if (sortDescending) {
          items.sort((a, b) => b.studyMs.compareTo(a.studyMs));
        }
        return (items: items, succeeded: true, isAuthError: false);
      }
    }
    if (results.any((r) => r.succeeded)) {
      return (
        items: const <GroupMemberModel>[],
        succeeded: true,
        isAuthError: false,
      );
    }
    if (results.any((r) => r.isAuthError)) {
      return (
        items: const <GroupMemberModel>[],
        succeeded: false,
        isAuthError: true,
      );
    }
    return (
      items: const <GroupMemberModel>[],
      succeeded: false,
      isAuthError: false,
    );
  }

  Future<GroupListResult> fetchMembersResult(
    int groupId, {
    int countryId = ApiConstants.defaultCountryId,
    int version = ApiConstants.defaultVersion,
  }) async {
    final results = await Future.wait([
      _loadMembersResultFrom(
        '${ApiConstants.groupMembers}?groupID=$groupId&countryID=$countryId'
        '&isLooking=false&version=$version',
      ),
      _loadMembersResultFrom('${ApiConstants.groupMembers}?groupID=$groupId'),
    ]);
    return _mergeRacedResults(results);
  }

  Future<List<GroupMemberModel>> fetchMembers(
    int groupId, {
    int countryId = ApiConstants.defaultCountryId,
    int version = ApiConstants.defaultVersion,
  }) async {
    final result = await fetchMembersResult(
      groupId,
      countryId: countryId,
      version: version,
    );
    return result.items;
  }

  Future<GroupListResult> fetchGroupRanksResult(
    int groupId, {
    String period = 'week',
    int countryId = ApiConstants.defaultCountryId,
    int categoryId = 0,
    DateTime? referenceDate,
    Duration? gmtOffset,
    int? resetHour,
  }) async {
    final now = referenceDate ?? DateTime.now();
    final useCountryRule = gmtOffset != null || resetHour != null;
    final DateTime effectiveDay = useCountryRule
        ? DateTime.parse(
            StudyDayHelper.studyDateYmd(
              now,
              gmtOffset: gmtOffset ?? now.timeZoneOffset,
              resetHour: resetHour ?? StudyDayHelper.defaultResetHour,
            ),
          )
        : (period == 'day' ? StudyDateHelper.getStudyDate(now) : now);
    final DateTime refDate;
    if (period == 'month') {
      refDate = DateTime(effectiveDay.year, effectiveDay.month, 1);
    } else if (period == 'week') {
      final monday =
          effectiveDay.subtract(Duration(days: effectiveDay.weekday - 1));
      refDate = DateTime(monday.year, monday.month, monday.day);
    } else {
      refDate = effectiveDay;
    }
    final dateStr = '${refDate.year}-${refDate.month}-${refDate.day}';
    final query = 'type=$period&countryID=$countryId&categoryID=$categoryId'
        '&groupID=$groupId&isCam=false&date=$dateStr&page=1';

    final results = await Future.wait([
      _loadMembersResultFrom('/logs/group/member/ranks?$query'),
      _loadMembersResultFrom(
        '${ApiConstants.metadataCdnUrl}/logs/group/member/ranks?$query',
      ),
    ]);
    return _mergeRacedResults(results, sortDescending: true);
  }

  Future<List<GroupMemberModel>> fetchGroupRanks(
    int groupId, {
    String period = 'week',
    int countryId = ApiConstants.defaultCountryId,
    int categoryId = 0,
    DateTime? referenceDate,
    Duration? gmtOffset,
    int? resetHour,
  }) async {
    final result = await fetchGroupRanksResult(
      groupId,
      period: period,
      countryId: countryId,
      categoryId: categoryId,
      referenceDate: referenceDate,
      gmtOffset: gmtOffset,
      resetHour: resetHour,
    );
    return result.items;
  }

  Future<List<GroupMemberModel>> fetchWeeklyRanks(
    int groupId, {
    int countryId = ApiConstants.defaultCountryId,
    int categoryId = 0,
    Duration? gmtOffset,
    int? resetHour,
  }) =>
      fetchGroupRanks(
        groupId,
        period: 'week',
        countryId: countryId,
        categoryId: categoryId,
        gmtOffset: gmtOffset,
        resetHour: resetHour,
      );

  Future<bool> shakeMember({
    required int groupId,
    required int targetUserId,
    String from = '',
  }) async {
    try {
      final response = await _apiClient.post(
        ApiConstants.groupShake,
        data: {
          'user_id': targetUserId,
          'group_id': groupId,
          'from': from,
        },
      );
      final data = response.data;
      return data is Map && data['s'] == true;
    } catch (_) {}
    return false;
  }

  Future<bool> shakeAllMembers(int groupId, {String from = ''}) async {
    try {
      final response = await _apiClient.post(
        '/group/push/shake/all',
        data: {'groupID': groupId, 'from': from},
      );
      final data = response.data;
      return data is Map && data['s'] == true;
    } catch (_) {}
    return false;
  }

  Future<bool> joinGroup(
    int groupId, {
    String? nickname,
    int? studiconId,
    String? password,
  }) async {
    try {
      final payload = <String, dynamic>{
        'id': groupId,
        'release': true,
        'canCam': true,
        'studiconID': studiconId,
        'nickname': nickname ?? trMsg('common_user', fallback: 'User'),
        'p': true,
      };
      if (password != null && password.isNotEmpty) {
        payload['pw'] = password;
      }

      final response = await _apiClient.post(
        '/group/join/v2',
        data: payload,
      );
      final data = response.data;
      if (data is Map && data['s'] == true) {
        return true;
      }
    } catch (_) {}

    try {
      final response = await _apiClient.post(
        '/group/join/v2',
        data: {'group_id': groupId, 'id': groupId},
      );
      final data = response.data;
      return data is Map && data['s'] == true;
    } catch (_) {}
    return false;
  }

  Future<bool> updateGroupMemberStudicon({
    required int groupId,
    required int studiconId,
    String? nickname,
  }) async {
    try {
      final payload = <String, dynamic>{
        'id': groupId,
        'studiconID': studiconId,
        'release': true,
        'canCam': true,
        'p': true,
      };
      if (nickname != null && nickname.isNotEmpty) {
        payload['nickname'] = nickname;
      }

      final response = await _apiClient.post(
        '/group/join/v2',
        data: payload,
      );
      final data = response.data;
      if (data is Map && data['s'] == true) {
        return true;
      }
    } catch (_) {}

    try {
      final response = await _apiClient.post(
        '/group/member/setting',
        data: {
          'groupID': groupId,
          'studiconID': studiconId,
          if (nickname != null) 'nickname': nickname,
        },
      );
      final data = response.data;
      if (data is Map && data['s'] == true) {
        return true;
      }
    } catch (_) {}

    return false;
  }

  Future<bool> leaveGroup(int groupId) async {
    try {
      final response = await _apiClient.post(
        '/group/leave/v2',
        data: {'id': groupId, 'group_id': groupId},
      );
      final data = response.data;
      return data is Map && data['s'] == true;
    } catch (_) {}
    return false;
  }
}
