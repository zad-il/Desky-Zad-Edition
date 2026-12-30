import '../../core/api/api_client.dart';
import '../../core/constants/api_constants.dart';
import '../../core/utils/study_date_helper.dart';
import '../models/group_model.dart';
import '../models/group_member_model.dart';
import '../../core/localization/app_translation.dart';

class GroupRepository {
  final ApiClient _apiClient;

  GroupRepository({ApiClient? apiClient})
      : _apiClient = apiClient ?? ApiClient();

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

  /// Runs one request and returns the parsed members, or an empty list when the
  /// request fails, so several candidates can be raced together.
  Future<List<GroupMemberModel>> _loadMembersFrom(String path) async {
    try {
      final response = await _apiClient.get(path);
      return _membersFrom(response.data);
    } catch (_) {
      return const <GroupMemberModel>[];
    }
  }

  Future<List<GroupMemberModel>> fetchMembers(
    int groupId, {
    int countryId = ApiConstants.defaultCountryId,
    int version = ApiConstants.defaultVersion,
  }) async {
    // Both request shapes are valid. Racing them means a slow or empty first
    // one no longer costs a second sequential wait before the grid can render.
    final results = await Future.wait([
      _loadMembersFrom(
        '${ApiConstants.groupMembers}?groupID=$groupId&countryID=$countryId'
        '&isLooking=false&version=$version',
      ),
      _loadMembersFrom('${ApiConstants.groupMembers}?groupID=$groupId'),
    ]);
    for (final members in results) {
      if (members.isNotEmpty) return members;
    }
    return [];
  }

  Future<List<GroupMemberModel>> fetchGroupRanks(
    int groupId, {
    String period = 'week',
    int countryId = ApiConstants.defaultCountryId,
    int categoryId = 0,
    DateTime? referenceDate,
  }) async {
    final now = referenceDate ?? DateTime.now();
    final DateTime refDate;
    if (period == 'month') {
      refDate = DateTime(now.year, now.month, 1);
    } else if (period == 'week') {
      final monday = now.subtract(Duration(days: now.weekday - 1));
      refDate = DateTime(monday.year, monday.month, monday.day);
    } else {
      refDate = StudyDateHelper.getStudyDate(now);
    }
    final dateStr = '${refDate.year}-${refDate.month}-${refDate.day}';
    final query = 'type=$period&countryID=$countryId&categoryID=$categoryId'
        '&groupID=$groupId&isCam=false&date=$dateStr&page=1';

    // Both hosts answer this route. Racing them keeps the worst case at one
    // wait instead of two sequential timeouts — which is what left the group
    // ranking tab on a spinner for ~10-15 seconds.
    final results = await Future.wait([
      _loadMembersFrom('/logs/group/member/ranks?$query'),
      _loadMembersFrom(
        '${ApiConstants.metadataCdnUrl}/logs/group/member/ranks?$query',
      ),
    ]);
    for (final members in results) {
      if (members.isNotEmpty) {
        members.sort((a, b) => b.studyMs.compareTo(a.studyMs));
        return members;
      }
    }
    return [];
  }

  Future<List<GroupMemberModel>> fetchWeeklyRanks(
    int groupId, {
    int countryId = ApiConstants.defaultCountryId,
    int categoryId = 0,
  }) =>
      fetchGroupRanks(groupId,
          period: 'week', countryId: countryId, categoryId: categoryId);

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

  Future<List<GroupModel>> fetchExploreGroups({
    int categoryId = 0,
    String orderType = 'promotedAt',
    int page = 1,
    int countryId = 23,
    String? query,
  }) async {
    try {
      final queryParams = <String, String>{
        'category_id': categoryId.toString(),
        'order_type': orderType,
        'only_available': 'false',
        'only_open': 'false',
        'only_cam': 'false',
        'page': page.toString(),
        'country_id': countryId.toString(),
        'p': 'true',
      };
      if (query != null && query.trim().isNotEmpty) {
        queryParams['q'] = query.trim();
      }

      final queryString = Uri(queryParameters: queryParams).query;
      final response = await _apiClient.get('/group/list-new-2?$queryString');

      final data = response.data;
      if (data is Map) {
        final list = data['gs'] ?? data['g'] ?? data['groups'] ?? data['list'];
        if (list is List) {
          return list
              .whereType<Map>()
              .map((g) => GroupModel.fromJson(Map<String, dynamic>.from(g)))
              .toList();
        }
      }
    } catch (_) {}

    return [];
  }

  Future<List<GroupModel>> searchGroups(String query,
      {int categoryId = 0, int countryId = 23}) async {
    return fetchExploreGroups(
        query: query, categoryId: categoryId, countryId: countryId);
  }

  Future<Map<String, dynamic>?> fetchGroupSearchInfo(int groupId) async {
    try {
      final response =
          await _apiClient.get('/group/search-info/v2?groupID=$groupId');
      if (response.data is Map) {
        return Map<String, dynamic>.from(response.data as Map);
      }
    } catch (_) {}
    return null;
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
        'nickname': nickname ?? trMsg('common_user', fallback: 'Usuário'),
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
