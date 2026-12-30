import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:desky/core/api/api_client.dart';
import 'package:desky/core/api/auth_interceptor.dart';
import 'package:desky/core/localization/app_translation.dart';
import 'package:desky/core/storage/secure_storage.dart';
import 'package:desky/data/models/subject_model.dart';
import 'package:desky/data/repositories/offline_sync_repository.dart';
import 'package:desky/data/repositories/subject_repository.dart';
import 'package:desky/data/repositories/timer_repository.dart';
import 'package:desky/features/ranks/widgets/cumulative_and_quarter.dart';
import 'package:desky/features/ranks/widgets/heatmap_grid.dart';
import 'package:desky/features/ranks/stats_derivations.dart';
import 'package:desky/features/timer/timer_notifier.dart';

class _CapturingInterceptorHandler extends RequestInterceptorHandler {
  RequestOptions? passedOptions;

  @override
  void next(RequestOptions requestOptions) {
    passedOptions = requestOptions;
  }
}

class _DelayedTimerRepository extends TimerRepository {
  final Completer<void> started = Completer<void>();
  final Completer<void> release = Completer<void>();

  @override
  Future<Map<String, dynamic>?> stopStudy({
    required String subjectTitle,
    required int subjectId,
    required DateTime stopAt,
    required int studyMs,
    required DateTime startAt,
  }) async {
    if (!started.isCompleted) started.complete();
    await release.future;
    return {'s': true};
  }
}

class _StubApiClient extends ApiClient {
  _StubApiClient(this.response) : super(customDio: Dio());

  final Map<String, dynamic> response;

  @override
  Future<Response<dynamic>> post(
    String path, {
    dynamic data,
    Options? options,
    String? baseUrl,
  }) async {
    return Response(
      requestOptions: RequestOptions(path: path),
      data: response,
      statusCode: 200,
    );
  }
}

class _NoopSubjectRepository extends SubjectRepository {
  @override
  Future<SubjectFetchResult> fetchSubjectsData({
    String language = 'en',
    String timezone = 'UTC',
    int version = 1,
  }) async =>
      const SubjectFetchResult(subjects: [], todayTotalMs: 0);

  @override
  Future<bool> deleteSubject(int subjectId) async => true;

  @override
  Future<bool> archiveSubject(int subjectId, bool isArchived) async => true;
}

class _NoopTimerRepository extends TimerRepository {
  DateTime? serverStopAt;

  @override
  Future<Map<String, dynamic>?> fetchDailyLog(
    DateTime date, {
    Duration? gmtOffset,
    int resetHour = 5,
  }) async =>
      {
        's': true,
        'dl': {
          'is': false,
          if (serverStopAt != null) 'sp': serverStopAt!.toIso8601String(),
        },
      };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('AuthInterceptor omits Authorization header when token is missing', () async {
    final interceptor = AuthInterceptor(const KeyringlessSecureStorage());
    final options = RequestOptions(path: '/test');
    final handler = _CapturingInterceptorHandler();

    await interceptor.onRequest(options, handler);

    expect(handler.passedOptions, isNotNull);
    expect(handler.passedOptions!.headers.containsKey('Authorization'), isFalse);
  });

  test('OfflineSyncRepository preserves sessions enqueued during syncAllPending', () async {
    final prefs = await SharedPreferences.getInstance();
    final timerRepo = _DelayedTimerRepository();
    final syncRepo = OfflineSyncRepository(
      timerRepository: timerRepo,
      prefs: prefs,
    );
    final t0 = DateTime(2026, 12, 1, 9, 0);

    await syncRepo.enqueueSession(
      subjectId: 1,
      subjectTitle: 'Math',
      startAt: t0,
      stopAt: t0.add(const Duration(minutes: 30)),
      studyMs: 1800000,
    );

    final syncFuture = syncRepo.syncAllPending();
    await timerRepo.started.future;

    await syncRepo.enqueueSession(
      subjectId: 2,
      subjectTitle: 'Physics',
      startAt: t0.add(const Duration(hours: 1)),
      stopAt: t0.add(const Duration(hours: 2)),
      studyMs: 3600000,
    );

    timerRepo.release.complete();
    final result = await syncFuture;

    expect(result.totalSynced, 1);
    expect(result.remaining, 1);
    final remaining = await syncRepo.getPendingSessions();
    expect(remaining, hasLength(1));
    expect(remaining.first.subjectTitle, 'Physics');
  });

  test('SubjectRepository does not double-count subjects present in dl.ls and dl.ss', () async {
    final repo = SubjectRepository(
      apiClient: _StubApiClient({
        's': true,
        'ss': [
          {'id': 1, 'tt': 'Math', 'sm': 0, 'or': 1, 'co': 4292557552, 'dl': false},
          {'id': 2, 'tt': 'Bio', 'sm': 0, 'or': 2, 'co': 4284513675, 'dl': false},
        ],
        'dl': {
          'sm': 5400000,
          'ls': [
            {'id': 1, 'sb': 'Math', 'sm': 3600000},
          ],
          'ss': [
            {'id': 1, 'tt': 'Math', 'sm': 3600000},
            {'id': 2, 'tt': 'Bio', 'sm': 1800000},
          ],
        },
      }),
    );

    final result = await repo.fetchSubjectsData();
    final math = result.subjects.firstWhere((s) => s.id == 1);
    final bio = result.subjects.firstWhere((s) => s.id == 2);

    expect(math.studyMs, 3600000);
    expect(bio.studyMs, 1800000);
  });

  test('TimerNotifier clears sessionStartAt on server stop and currentSubject when last subject removed', () async {
    final timerRepo = _NoopTimerRepository();
    final notifier = TimerNotifier(
      timerRepository: timerRepo,
      subjectRepository: _NoopSubjectRepository(),
    );
    await notifier.ready;
    const subject = SubjectModel(id: 1, title: 'Solo', colorInt: 4292557552);
    final startAt = DateTime.now().subtract(const Duration(minutes: 10));
    timerRepo.serverStopAt = DateTime.now();
    notifier.state = notifier.state.copyWith(
      isRunning: true,
      subjects: [subject],
      currentSubject: subject,
      sessionStartAt: startAt,
      restStartAt: DateTime.now().subtract(const Duration(minutes: 5)),
    );

    await notifier.reconcileWithServer();
    expect(notifier.state.isRunning, isFalse);
    expect(notifier.state.sessionStartAt, isNull);
    expect(notifier.state.restStartAt, isNull);

    notifier.state = notifier.state.copyWith(
      subjects: [subject],
      currentSubject: subject,
    );
    await notifier.deleteSubject(subject.id);
    expect(notifier.state.subjects, isEmpty);
    expect(notifier.state.currentSubject, isNull);

    notifier.state = notifier.state.copyWith(
      subjects: [subject],
      currentSubject: subject,
    );
    await notifier.archiveSubject(subject.id, true);
    expect(notifier.state.currentSubject, isNull);
    notifier.dispose();
  });

  testWidgets('HeatmapGrid and CumulativeSubjectCard guard short input lists/labels', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appTranslationProvider.overrideWith(
            (ref) => AppTranslationNotifier(ref)
              ..state = const AppTranslation(languageCode: 'en'),
          ),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  const HeatmapGrid(hourlyLogs: {'2026-12-01': [10, 20]}),
                  CumulativeSubjectCard(
                    series: StatsDerivations.cumulativeBySubject({
                      'bad': {'Math': 3600000},
                    }),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
