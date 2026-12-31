import 'dart:async';
import 'package:desky/data/models/subject_model.dart';
import 'package:desky/data/repositories/offline_sync_repository.dart';
import 'package:desky/data/repositories/subject_repository.dart';
import 'package:desky/data/repositories/timer_repository.dart';
import 'package:desky/features/timer/timer_notifier.dart';
import 'package:desky/features/timer/timer_session_store.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Phase6TimerRepository extends TimerRepository {
  bool offlineOnStart = false;
  Completer<bool>? startGate;
  Map<String, dynamic>? reloadPayload;
  int stopCalls = 0;

  @override
  Future<bool> startStudy({
    required String subjectTitle,
    required int subjectId,
    required DateTime startAt,
    int? taskId,
  }) async {
    if (startGate != null) return startGate!.future;
    if (offlineOnStart) {
      throw DioException(
        requestOptions: RequestOptions(path: '/study/start'),
        type: DioExceptionType.connectionError,
        message: 'No internet',
      );
    }
    return true;
  }

  @override
  Future<StudySubmitResult> stopStudyDetailed({
    required String subjectTitle,
    required int subjectId,
    required DateTime stopAt,
    required int studyMs,
    required DateTime startAt,
  }) async {
    stopCalls++;
    return StudySubmitResult.success({
      's': true,
      'dl': {'sm': studyMs, 'ad': 0},
    });
  }

  @override
  Future<Map<String, dynamic>?> fetchReloadInfo({
    bool includeSubjects = false,
    String language = 'en',
    String timezone = 'America/Sao_Paulo',
    int version = 810041,
  }) async =>
      reloadPayload;

  @override
  Future<Map<String, dynamic>?> fetchDailyLog(
    DateTime date, {
    Duration? gmtOffset,
    int resetHour = 5,
  }) async =>
      null;
}

class _Phase6SubjectRepository extends SubjectRepository {
  bool fromCache = false;
  int todayTotalMs = 0;

  @override
  Future<SubjectFetchResult> fetchSubjectsData({
    String language = 'en',
    String timezone = 'UTC',
    int version = 810041,
    Duration? gmtOffset,
  }) async =>
      SubjectFetchResult(
        subjects: [
          SubjectModel(
            id: 1,
            title: 'Math',
            colorInt: 0xFF1A6BFF,
            studyMs: fromCache ? 0 : todayTotalMs,
          ),
        ],
        todayTotalMs: fromCache ? 0 : todayTotalMs,
        fromCache: fromCache,
      );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('offline start stays running on reconnect, updates todayTotalMs with liveElapsed, and keeps ticking cleanly', () async {
    final prefs = await SharedPreferences.getInstance();
    final timerRepo = _Phase6TimerRepository()..offlineOnStart = true;
    final subjectRepo = _Phase6SubjectRepository()..fromCache = true;
    final syncRepo = OfflineSyncRepository(
      timerRepository: timerRepo,
      prefs: prefs,
    );
    final store = TimerSessionStore(prefs: prefs);

    final notifier = TimerNotifier(
      timerRepository: timerRepo,
      subjectRepository: subjectRepo,
      offlineSyncRepository: syncRepo,
      sessionStore: store,
    );
    addTearDown(notifier.dispose);
    await notifier.ready;
    await notifier.loadSubjects();

    await notifier.startStudy();
    expect(notifier.state.isRunning, isTrue);
    expect((await store.load())?.serverConfirmed, isFalse);

    // Simulate 5 minutes studied offline (server total still 0).
    notifier.state = notifier.state.copyWith(
      sessionStartAt: DateTime.now().subtract(const Duration(minutes: 5)),
      sessionElapsedMs: 300000,
      todayTotalMs: 300000,
    );

    // Reconnect: server reports p.is=false and 2h (7200000ms) from another device.
    timerRepo.reloadPayload = {
      's': true,
      'p': {'is': false},
      'dl': {'sm': 7200000, 'ad': 0},
    };
    await notifier.reconcileWithServer();

    expect(notifier.state.isRunning, isTrue);
    expect(notifier.state.todayTotalMs, 7500000);
    expect(await syncRepo.getPendingSessions(), isEmpty);

    // Fresh loadSubjects() preserves 2h + liveElapsed.
    subjectRepo.fromCache = false;
    subjectRepo.todayTotalMs = 7200000;
    await notifier.loadSubjects();
    expect(notifier.state.isRunning, isTrue);
    expect(notifier.state.todayTotalMs, 7500000);

    // Wait for one real 1s tick and verify total moves forward instead of reverting.
    await Future<void>.delayed(const Duration(milliseconds: 1150));
    expect(notifier.state.todayTotalMs, greaterThanOrEqualTo(7500500));
  });

  test('offline start -> reconnect -> pauseStudy skips /study/stop, enqueues serverStarted=false, and requests sync', () async {
    final prefs = await SharedPreferences.getInstance();
    final timerRepo = _Phase6TimerRepository()..offlineOnStart = true;
    final subjectRepo = _Phase6SubjectRepository()..fromCache = true;
    final syncRepo = OfflineSyncRepository(
      timerRepository: timerRepo,
      prefs: prefs,
    );
    var syncRequested = 0;

    final notifier = TimerNotifier(
      timerRepository: timerRepo,
      subjectRepository: subjectRepo,
      offlineSyncRepository: syncRepo,
      onRequestSync: () => syncRequested++,
    );
    addTearDown(notifier.dispose);
    await notifier.ready;
    await notifier.loadSubjects();

    await notifier.startStudy();
    notifier.state = notifier.state.copyWith(
      sessionStartAt: DateTime.now().subtract(const Duration(minutes: 5)),
      sessionElapsedMs: 300000,
      todayTotalMs: 300000,
    );

    subjectRepo.fromCache = false;
    subjectRepo.todayTotalMs = 7200000;
    await notifier.loadSubjects();
    expect(notifier.state.todayTotalMs, 7500000);

    await notifier.pauseStudy();

    expect(timerRepo.stopCalls, 0);
    expect(syncRequested, 1);
    expect(notifier.state.isPaused, isTrue);
    expect(notifier.state.todayTotalMs, 7500000);

    final pending = await syncRepo.getPendingSessions();
    expect(pending, hasLength(1));
    expect(pending.first.serverStarted, isFalse);
    expect(pending.first.studyMs, 300000);
  });

  test('offline start -> reconnect -> stopStudy skips /study/stop, enqueues serverStarted=false, and preserves total', () async {
    final prefs = await SharedPreferences.getInstance();
    final timerRepo = _Phase6TimerRepository()..offlineOnStart = true;
    final subjectRepo = _Phase6SubjectRepository()..fromCache = true;
    final syncRepo = OfflineSyncRepository(
      timerRepository: timerRepo,
      prefs: prefs,
    );
    var syncRequested = 0;

    final notifier = TimerNotifier(
      timerRepository: timerRepo,
      subjectRepository: subjectRepo,
      offlineSyncRepository: syncRepo,
      onRequestSync: () => syncRequested++,
    );
    addTearDown(notifier.dispose);
    await notifier.ready;
    await notifier.loadSubjects();

    await notifier.startStudy();
    notifier.state = notifier.state.copyWith(
      sessionStartAt: DateTime.now().subtract(const Duration(minutes: 4)),
      sessionElapsedMs: 240000,
      todayTotalMs: 240000,
    );

    subjectRepo.fromCache = false;
    subjectRepo.todayTotalMs = 7200000;
    await notifier.loadSubjects();
    expect(notifier.state.todayTotalMs, 7440000);

    await notifier.stopStudy();

    expect(timerRepo.stopCalls, 0);
    expect(syncRequested, 1);
    expect(notifier.state.isRunning, isFalse);
    expect(notifier.state.isPaused, isFalse);
    expect(notifier.state.todayTotalMs, 7440000);

    final pending = await syncRepo.getPendingSessions();
    expect(pending, hasLength(1));
    expect(pending.first.serverStarted, isFalse);
    expect(pending.first.studyMs, 240000);
  });

  test('rapid pauseStudy and stopStudy while /study/start is in flight still call /study/stop', () async {
    final prefs = await SharedPreferences.getInstance();
    final timerRepo = _Phase6TimerRepository()..startGate = Completer<bool>();
    final subjectRepo = _Phase6SubjectRepository();
    final syncRepo = OfflineSyncRepository(
      timerRepository: timerRepo,
      prefs: prefs,
    );

    final notifier = TimerNotifier(
      timerRepository: timerRepo,
      subjectRepository: subjectRepo,
      offlineSyncRepository: syncRepo,
    );
    addTearDown(notifier.dispose);
    await notifier.ready;
    await notifier.loadSubjects();

    final start1 = notifier.startStudy();
    await notifier.pauseStudy();
    timerRepo.startGate!.complete(true);
    await start1;
    expect(timerRepo.stopCalls, 1);

    timerRepo.startGate = Completer<bool>();
    final start2 = notifier.startStudy();
    await notifier.stopStudy();
    timerRepo.startGate!.complete(true);
    await start2;
    expect(timerRepo.stopCalls, 2);
  });

  test('resumed session loadSubjects uses sessionElapsedMs - lastSyncedSessionElapsedMs without double-counting', () async {
    final timerRepo = _Phase6TimerRepository();
    final subjectRepo = _Phase6SubjectRepository()..todayTotalMs = 600000;

    final notifier = TimerNotifier(
      timerRepository: timerRepo,
      subjectRepository: subjectRepo,
    );
    addTearDown(notifier.dispose);
    await notifier.ready;
    await notifier.loadSubjects();

    // 10m already synced on server, plus 2m new live segment (12m session total).
    notifier.state = notifier.state.copyWith(
      isRunning: true,
      isPaused: false,
      sessionElapsedMs: 720000,
      lastSyncedSessionElapsedMs: 600000,
      todayTotalMs: 720000,
    );

    await notifier.loadSubjects();
    expect(notifier.state.todayTotalMs, 720000);
  });

  test('TimerSessionSnapshot persists serverConfirmed and defaults legacy snapshots to false', () {
    final now = DateTime.utc(2026, 12, 31, 10, 0);
    final confirmed = TimerSessionSnapshot(
      subjectId: 1,
      subjectTitle: 'Math',
      startAt: now,
      serverConfirmed: true,
    );
    final encoded = confirmed.toJson();
    expect(encoded['server_confirmed'], isTrue);
    expect(TimerSessionSnapshot.fromJson(encoded).serverConfirmed, isTrue);

    final legacy = TimerSessionSnapshot.fromJson({
      'subject_id': 1,
      'subject_title': 'Math',
      'start_at': now.millisecondsSinceEpoch,
    });
    expect(legacy.serverConfirmed, isFalse);
    expect(legacy.disconnectedDuringSession, isFalse);
  });
}
