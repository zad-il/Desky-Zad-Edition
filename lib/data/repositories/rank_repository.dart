import '../../core/api/api_client.dart';

class RankRepository {
  final ApiClient _apiClient;

  RankRepository({ApiClient? apiClient})
      : _apiClient = apiClient ?? ApiClient.shared;

  /// Study milliseconds per day ('yyyy-MM-dd') for any date range.
  Future<Map<String, int>> fetchDailyStudyMs({
    required int userId,
    required String startDate,
    required String endDate,
  }) async {
    final data = await fetchUserStats(
      userId: userId,
      startDate: startDate,
      endDate: endDate,
    );
    final rawLogs = data['ls'];
    final byDay = <String, int>{};
    if (rawLogs is List) {
      for (final log in rawLogs) {
        if (log is Map<String, dynamic>) {
          final day = log['dt'] as String? ?? '';
          if (day.isEmpty) continue;
          byDay[day] = (byDay[day] ?? 0) + (log['sm'] as int? ?? 0);
        }
      }
    }
    return byDay;
  }

  Future<Map<String, dynamic>> fetchUserStats({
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
      if (data is Map<String, dynamic> && data['s'] == true) {
        return data;
      }
    } catch (_) {}

    return {'ls': [], 'ss': []};
  }
}
