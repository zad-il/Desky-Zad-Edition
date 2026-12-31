import 'dart:async';
import 'dart:convert';

import 'package:desky/core/api/api_client.dart';
import 'package:desky/core/constants/api_constants.dart';
import 'package:desky/core/network/connection_controller.dart';
import 'package:desky/core/utils/study_day_helper.dart';
import 'package:desky/data/models/subject_model.dart';
import 'package:desky/data/repositories/offline_sync_repository.dart';
import 'package:desky/data/repositories/subject_repository.dart';
import 'package:desky/data/repositories/timer_repository.dart';
import 'package:desky/features/timer/offline_sync_notifier.dart';
import 'package:desky/features/timer/timer_notifier.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) =>
      handler(options);

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonBody(Map<String, dynamic> body, [int status = 200]) {
  return ResponseBody.fromString(
    jsonEncode(body),
    status,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

class _DelayedAddTimerRepo extends TimerRepository {
  int addCalls = 0;
  final Completer<void> started = Completer<void>();
  final Completer<void> release = Completer<void>();

  @override
  Future<StudySubmitResult> addStudySession({
    required String subjectTitle,
    required DateTime startAt,
    required int durationMs,
    required String studyDateYmdNoPad,
  }) async {
    addCalls++;
    if (!started.isCompleted) started.complete();
    await release.future;
    return const StudySubmitResult.success({'s': true});
  }
}

class _FlakySubjectRepo extends SubjectRepository {
  bool offline = false;
  SubjectFetchResult liveResult = const SubjectFetchResult(
    subjects: [SubjectModel(id: 10, title: 'Math', colorInt: 4292557552, studyMs: 600000)],
    todayTotalMs: 600000,
  );

  @override
  Future<SubjectFetchResult> fetchSubjectsData({
    String language = 'en',
    String timezone = 'UTC',
    int version = 1,
    Duration? gmtOffset,
  }) async {
    if (offline) {
      return const SubjectFetchResult(
        subjects: [SubjectModel(id: 10, title: 'Math', colorInt: 4292557552)],
        todayTotalMs: 0,
        fromCache: true,
      );
    }
    return liveResult;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('ConnectionController transitions online -> offline -> probeNow(/time/) -> online and 401 -> sessionExpired', () async {
    int mode = 0;
    final recordedPaths = <String>[];
    final serverEpoch = DateTime.now().millisecondsSinceEpoch + 5000;

    final dio = Dio(BaseOptions(validateStatus: (s) => s != null && s < 500));
    dio.httpClientAdapter = _StubAdapter((options) async {
      recordedPaths.add(options.path);
      if (mode == 1) {
        return _jsonBody({'s': true, 't': serverEpoch}, 200);
      }
      if (mode == 2) {
        return _jsonBody({'s': false, 'm': 'Unauthorized'}, 401);
      }
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
        message: 'No network',
      );
    });

    final controller = ConnectionController(
      apiClient: ApiClient(customDio: dio),
      backoffSteps: const [Duration(hours: 1)],
    );
    addTearDown(controller.dispose);

    expect(controller.state.status, ConnectionStatus.online);

    controller.reportOffline('No internet');
    expect(controller.state.status, ConnectionStatus.offline);

    mode = 1;
    final recovered = await controller.probeNow();
    expect(recovered, isTrue);
    expect(controller.state.status, ConnectionStatus.online);
    expect(recordedPaths.last, ApiConstants.timeSync);
    expect(controller.state.serverClockOffsetMs, greaterThan(0));

    controller.reportOffline('Dropped');
    mode = 2;
    final authFailed = await controller.probeNow();
    expect(authFailed, isFalse);
    expect(controller.state.status, ConnectionStatus.sessionExpired);

    // reportOnline must not escape sessionExpired without resetAuthSession.
    controller.reportOnline();
    expect(controller.state.status, ConnectionStatus.sessionExpired);

    controller.resetAuthSession();
    expect(controller.state.status, ConnectionStatus.online);
  });

  test('pure offline session (serverStarted: false) submits via POST /study/add with exact payload', () async {
    final prefs = await SharedPreferences.getInstance();
    final requests = <({String path, Map<String, dynamic> body})>[];

    final dio = Dio(BaseOptions(validateStatus: (s) => s != null && s < 500));
    dio.httpClientAdapter = _StubAdapter((options) async {
      requests.add((
        path: options.path,
        body: Map<String, dynamic>.from(options.data as Map),
      ));
      return _jsonBody({'s': true, 'l': {'sm': 900000, 'ad': true}});
    });

    final syncRepo = OfflineSyncRepository(
      timerRepository: TimerRepository(apiClient: ApiClient(customDio: dio)),
      prefs: prefs,
    );

    final startAt = DateTime(2026, 8, 9, 16, 0);
    await syncRepo.enqueueSession(
      subjectId: 42,
      subjectTitle: 'History',
      startAt: startAt,
      stopAt: startAt.add(const Duration(minutes: 15)),
      studyMs: 900000,
      serverStarted: false,
      studyDate: '2026-8-9',
    );

    final res = await syncRepo.syncAllPending();
    expect(res.totalSynced, 1);
    expect(res.remaining, 0);
    expect(requests, hasLength(1));
    expect(requests.first.path, ApiConstants.studyAdd);
    expect(requests.first.body, {
      'sb': 'History',
      'date': '2026-8-9',
      'ms': 900000,
      'stm': startAt.millisecondsSinceEpoch,
      'addVersion': false,
    });
  });

  test('mid-session disconnect (serverStarted: true) tries /study/stop and deduplicates via reload/info', () async {
    final prefs = await SharedPreferences.getInstance();
    final startAt = DateTime.utc(2026, 8, 9, 16, 0, 0);
    final calledPaths = <String>[];

    final dio = Dio(BaseOptions(validateStatus: (s) => s != null && s < 500));
    dio.httpClientAdapter = _StubAdapter((options) async {
      calledPaths.add(options.path);
      if (options.path == ApiConstants.studyStop) {
        return _jsonBody({'s': false, 'c': '400', 'm': 'No active session'});
      }
      if (options.path == ApiConstants.reloadInfo) {
        return _jsonBody({
          's': true,
          'dl': {
            'ls': [
              {
                'sb': 'Physics',
                'sm': 1800000,
                'st': startAt.add(const Duration(seconds: 3)).toIso8601String(),
              },
            ],
          },
        });
      }
      return _jsonBody({'s': true});
    });

    final syncRepo = OfflineSyncRepository(
      timerRepository: TimerRepository(apiClient: ApiClient(customDio: dio)),
      prefs: prefs,
    );

    await syncRepo.enqueueSession(
      subjectId: 7,
      subjectTitle: 'Physics',
      startAt: startAt,
      stopAt: startAt.add(const Duration(minutes: 30)),
      studyMs: 1800000,
      serverStarted: true,
      studyDate: '2026-8-9',
    );

    final res = await syncRepo.syncAllPending();
    expect(res.totalSynced, 1);
    expect(res.remaining, 0);
    expect(calledPaths, [ApiConstants.studyStop, ApiConstants.reloadInfo]);
    expect(calledPaths, isNot(contains(ApiConstants.studyAdd)));
  });

  test('permanent s:false rejection preserves c/m, marks needsAttention, skips auto-drain, and discards cleanly', () async {
    final prefs = await SharedPreferences.getInstance();
    int addCalls = 0;

    final dio = Dio(BaseOptions(validateStatus: (s) => s != null && s < 500));
    dio.httpClientAdapter = _StubAdapter((options) async {
      addCalls++;
      return _jsonBody({'s': false, 'c': 'E_SUBJ', 'm': 'Unknown subject'});
    });

    final syncRepo = OfflineSyncRepository(
      timerRepository: TimerRepository(apiClient: ApiClient(customDio: dio)),
      prefs: prefs,
    );

    await syncRepo.enqueueSession(
      subjectId: 5,
      subjectTitle: 'Deleted Subject',
      startAt: DateTime(2026, 8, 9, 10),
      stopAt: DateTime(2026, 8, 9, 11),
      studyMs: 3600000,
      serverStarted: false,
      studyDate: '2026-8-9',
    );

    final first = await syncRepo.syncAllPending();
    expect(first.totalSynced, 0);
    expect(first.totalFailed, 1);
    expect(first.needsAttentionCount, 1);
    expect(first.lastErrorCode, 'E_SUBJ');
    expect(first.lastErrorMessage, 'Unknown subject');
    expect(addCalls, 1);

    final items = await syncRepo.getPendingSessions();
    expect(items, hasLength(1));
    expect(items.first.needsAttention, isTrue);
    expect(items.first.errorCode, 'E_SUBJ');
    expect(items.first.lastError, 'Unknown subject');

    // Auto-drain (includeNeedsAttention: false) must skip permanently rejected item.
    final second = await syncRepo.syncAllPending(includeNeedsAttention: false);
    expect(addCalls, 1);
    expect(second.remaining, 1);

    await syncRepo.discardSession(items.first.id);
    expect(await syncRepo.getPendingSessions(), isEmpty);
  });

  test('concurrent syncNow and auto-drain only send ONE HTTP request', () async {
    final prefs = await SharedPreferences.getInstance();
    final timerRepo = _DelayedAddTimerRepo();
    final syncRepo = OfflineSyncRepository(
      timerRepository: timerRepo,
      prefs: prefs,
    );
    await syncRepo.enqueueSession(
      subjectId: 3,
      subjectTitle: 'Chem',
      startAt: DateTime(2026, 8, 9, 12),
      stopAt: DateTime(2026, 8, 9, 12, 30),
      studyMs: 1800000,
      serverStarted: false,
      studyDate: '2026-8-9',
    );

    final notifier = OfflineSyncNotifier(
      repository: syncRepo,
      autoDrainInterval: const Duration(hours: 1),
    );
    addTearDown(notifier.dispose);

    final first = notifier.syncNow();
    await timerRepo.started.future;
    final second = notifier.syncNow();
    final third = syncRepo.syncAllPending();

    timerRepo.release.complete();
    await Future.wait([first, second, third]);

    expect(timerRepo.addCalls, 1);
    expect(await syncRepo.getPendingSessions(), isEmpty);
  });

  test('corrupt entry in queue JSON does not wipe valid sessions', () async {
    final prefs = await SharedPreferences.getInstance();
    final validJson = jsonEncode({
      'id': 'ok-1',
      'subjectId': 9,
      'subjectTitle': 'Bio',
      'startAt': DateTime(2026, 8, 9, 9).millisecondsSinceEpoch,
      'stopAt': DateTime(2026, 8, 9, 10).millisecondsSinceEpoch,
      'studyMs': 3600000,
      'createdAt': DateTime(2026, 8, 9, 10).millisecondsSinceEpoch,
    });
    await prefs.setStringList(
      'desky_offline_study_sessions',
      ['{broken json', validJson],
    );

    final syncRepo = OfflineSyncRepository(
      timerRepository: TimerRepository(apiClient: ApiClient(customDio: Dio())),
      prefs: prefs,
    );

    final sessions = await syncRepo.getPendingSessions();
    expect(sessions, hasLength(1));
    expect(sessions.first.id, 'ok-1');
    expect(sessions.first.subjectTitle, 'Bio');
  });

  test('SubjectRepository sums dl.sm + dl.ad and TimerNotifier preserves total with pending overlay', () async {
    final dio = Dio(BaseOptions(validateStatus: (s) => s != null && s < 500));
    dio.httpClientAdapter = _StubAdapter((options) async {
      return _jsonBody({
        's': true,
        'ss': [
          {'id': 10, 'tt': 'Math', 'co': 4292557552, 'or': 1, 'sm': 0, 'dl': false},
        ],
        'dl': {
          'sm': 25000,
          'ad': 120000,
          'ls': [
            {'sb': 'Math', 'sm': 25000, 'ad': false},
            {'sb': 'Math', 'sm': 120000, 'ad': true},
          ],
        },
      });
    });

    final subjectRepo = SubjectRepository(apiClient: ApiClient(customDio: dio));
    final parsed = await subjectRepo.fetchSubjectsData();
    expect(parsed.todayTotalMs, 145000);
    expect(parsed.subjects.first.studyMs, 145000);

    final prefs = await SharedPreferences.getInstance();
    final syncRepo = OfflineSyncRepository(
      timerRepository: TimerRepository(apiClient: ApiClient(customDio: dio)),
      prefs: prefs,
    );
    final flakySubjects = _FlakySubjectRepo();
    final timerNotifier = TimerNotifier(
      timerRepository: TimerRepository(apiClient: ApiClient(customDio: dio)),
      subjectRepository: flakySubjects,
      offlineSyncRepository: syncRepo,
    );
    addTearDown(timerNotifier.dispose);
    await timerNotifier.ready;
    await timerNotifier.loadSubjects();
    expect(timerNotifier.state.todayTotalMs, 600000);

    final now = DateTime.now();
    final studyDateNoPad = OfflineSyncRepository.studyDateNoPadFromYmd(
      StudyDayHelper.studyDateYmd(
        now,
        gmtOffset: now.timeZoneOffset,
        resetHour: StudyDayHelper.defaultResetHour,
      ),
    );
    await syncRepo.enqueueSession(
      subjectId: 10,
      subjectTitle: 'Math',
      startAt: now.subtract(const Duration(minutes: 5)),
      stopAt: now,
      studyMs: 300000,
      serverStarted: false,
      studyDate: studyDateNoPad,
    );

    // Offline cache fallback must keep last known server total AND overlay pending.
    flakySubjects.offline = true;
    await timerNotifier.loadSubjects();
    expect(timerNotifier.state.todayTotalMs, 900000);
    expect(timerNotifier.state.subjects.first.studyMs, 900000);
  });
}
