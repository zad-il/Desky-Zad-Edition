import '../../core/api/api_client.dart';

class RankRepository {
  final ApiClient _apiClient;

  RankRepository({ApiClient? apiClient})
      : _apiClient = apiClient ?? ApiClient.shared;

  /// Typed daily study map preserving failure state so UI keeps last good data.
  Future<({Map<String, int> data, bool succeeded})> fetchDailyStudyMsResult({
    required int userId,
    required String startDate,
    required String endDate,
  }) async {
    final result = await fetchUserStatsResult(
      userId: userId,
      startDate: startDate,
      endDate: endDate,
    );
    if (!result.succeeded) {
      return (data: const <String, int>{}, succeeded: false);
    }
    final rawLogs = result.data['ls'];
    final byDay = <String, int>{};
    if (rawLogs is List) {
      for (final log in rawLogs) {
        if (log is Map) {
          final day = log['dt'] as String? ?? '';
          if (day.isEmpty) continue;
          final sm = log['sm'];
          final ms = sm is num ? sm.toInt() : 0;
          byDay[day] = (byDay[day] ?? 0) + ms;
        }
      }
    }
    return (data: byDay, succeeded: true);
  }

  /// Study milliseconds per day ('yyyy-MM-dd') for any date range.
  Future<Map<String, int>> fetchDailyStudyMs({
    required int userId,
    required String startDate,
    required String endDate,
  }) async {
    final result = await fetchDailyStudyMsResult(
      userId: userId,
      startDate: startDate,
      endDate: endDate,
    );
    return result.data;
  }

  Future<({Map<String, dynamic> data, bool succeeded})> fetchUserStatsResult({
    required int userId,
    required String startDate,
    required String endDate,
  }) async {
    try {
      final response = await _apiClient.post(
        '/logs/range/days',
        data: {
          'id': userId,
          'isMember': true,
          'startDate': startDate,
          'endDate': endDate,
        },
      );

      final data = response.data;
      if (data is Map && data['s'] == true) {
        return (data: Map<String, dynamic>.from(data), succeeded: true);
      }
    } catch (_) {}

    return (data: <String, dynamic>{'ls': [], 'ss': []}, succeeded: false);
  }

  Future<Map<String, dynamic>> fetchUserStats({
    required int userId,
    required String startDate,
    required String endDate,
  }) async {
    final result = await fetchUserStatsResult(
      userId: userId,
      startDate: startDate,
      endDate: endDate,
    );
    return result.data;
  }
}
