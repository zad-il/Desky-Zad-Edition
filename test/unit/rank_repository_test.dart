import 'package:flutter_test/flutter_test.dart';
import 'package:dio/dio.dart';
import 'package:desky/core/api/api_client.dart';
import 'package:desky/data/repositories/rank_repository.dart';

class MockApiClient extends ApiClient {
  MockApiClient() : super(customDio: Dio());

  Map<String, dynamic>? postResponse;

  @override
  Future<Response<dynamic>> post(
    String path, {
    dynamic data,
    Options? options,
    String? baseUrl,
  }) async {
    return Response(
      requestOptions: RequestOptions(path: path),
      data: postResponse,
      statusCode: 200,
    );
  }
}

void main() {
  group('RankRepository Tests', () {
    late MockApiClient mockApiClient;
    late RankRepository repository;

    setUp(() {
      mockApiClient = MockApiClient();
      repository = RankRepository(apiClient: mockApiClient);
    });

    test('fetchUserStats sends POST to /logs/range/days and returns logs', () async {
      mockApiClient.postResponse = {
        's': true,
        'ls': [
          {'dt': '2026-08-10', 'sm': 18000000, 'sb': 'Matematica'},
        ],
        'ss': [],
      };

      final stats = await repository.fetchUserStats(
        userId: 101,
        startDate: '2026-08-01',
        endDate: '2026-08-31',
      );

      expect(stats['s'], isTrue);
      expect((stats['ls'] as List).length, equals(1));
    });

    test('fetchDailyStudyMs aggregates study milliseconds by date', () async {
      mockApiClient.postResponse = {
        's': true,
        'ls': [
          {'dt': '2026-08-10', 'sm': 3600000},
          {'dt': '2026-08-10', 'sm': 1800000},
          {'dt': '2026-08-11', 'sm': 7200000},
        ],
        'ss': [],
      };

      final byDay = await repository.fetchDailyStudyMs(
        userId: 101,
        startDate: '2026-08-01',
        endDate: '2026-08-31',
      );

      expect(byDay['2026-08-10'], equals(5400000));
      expect(byDay['2026-08-11'], equals(7200000));
    });
  });
}
