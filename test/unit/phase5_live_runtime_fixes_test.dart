import 'dart:async';
import 'package:desky/core/cdn/cdn_resolver.dart';
import 'package:desky/core/localization/app_translation.dart';
import 'package:desky/core/theme/app_colors.dart';
import 'package:desky/data/models/group_member_model.dart';
import 'package:desky/data/models/group_model.dart';
import 'package:desky/data/models/subject_model.dart';
import 'package:desky/data/models/user_model.dart';
import 'package:desky/data/repositories/auth_repository.dart';
import 'package:desky/data/repositories/group_repository.dart';
import 'package:desky/data/repositories/offline_sync_repository.dart';
import 'package:desky/data/repositories/settings_repository.dart';
import 'package:desky/data/repositories/subject_repository.dart';
import 'package:desky/data/repositories/timer_repository.dart';
import 'package:desky/features/auth/auth_notifier.dart';
import 'package:desky/features/groups/group_detail_screen.dart';
import 'package:desky/features/groups/widgets/member_live_timer.dart';
import 'package:desky/features/groups/widgets/member_sheet.dart';
import 'package:desky/features/profile/profile_screen.dart';
import 'package:desky/features/settings/settings_notifier.dart';
import 'package:desky/features/timer/timer_notifier.dart';
import 'package:desky/features/timer/timer_screen.dart';
import 'package:desky/features/timer/timer_session_store.dart';
import 'package:desky/shared/widgets/studicon_avatar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Phase5TimerRepository extends TimerRepository {
  Map<String, dynamic>? reloadPayload;
  StudySubmitResult stopResult =
      const StudySubmitResult.success({'s': true, 'dl': {'sm': 60000}});
  Completer<StudySubmitResult>? stopGate;
  int stopCalls = 0;

  @override
  Future<bool> startStudy({
    required String subjectTitle,
    required int subjectId,
    required DateTime startAt,
    int? taskId,
  }) async =>
      true;

  @override
  Future<StudySubmitResult> stopStudyDetailed({
    required String subjectTitle,
    required int subjectId,
    required DateTime stopAt,
    required int studyMs,
    required DateTime startAt,
  }) async {
    stopCalls++;
    if (stopGate != null) return stopGate!.future;
    return stopResult;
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

class _Phase5SubjectRepository extends SubjectRepository {
  int initialTodayMs;
  bool failMutations = false;

  _Phase5SubjectRepository({this.initialTodayMs = 0});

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
            colorInt: 0xFFFF7700,
            studyMs: initialTodayMs,
          ),
        ],
        todayTotalMs: initialTodayMs,
      );

  @override
  Future<bool> deleteSubject(int subjectId) async => !failMutations;

  @override
  Future<bool> updateSubject(SubjectModel subject) async => !failMutations;

  @override
  Future<bool> archiveSubject(int subjectId, bool isArchived) async =>
      !failMutations;
}

class _StaticGroupRepo extends GroupRepository {
  final List<GroupMemberModel> members;
  _StaticGroupRepo(this.members);

  @override
  Future<GroupListResult> fetchMembersResult(
    int groupId, {
    int countryId = 23,
    int version = 810041,
  }) async =>
      (items: members, succeeded: true, isAuthError: false);

  @override
  Future<GroupListResult> fetchGroupRanksResult(
    int groupId, {
    String period = 'week',
    int countryId = 23,
    int categoryId = 0,
    DateTime? referenceDate,
    Duration? gmtOffset,
    int? resetHour,
  }) async =>
      (items: members, succeeded: true, isAuthError: false);
}

class _ManualTimerNotifier extends TimerNotifier {
  _ManualTimerNotifier({
    required super.timerRepository,
    required super.subjectRepository,
  });

  void setTimerState(TimerState next) {
    state = next;
  }
}

class _SlowAuthRepo extends AuthRepository {
  int calls = 0;
  final Completer<void> gate = Completer<void>();

  @override
  Future<({bool succeeded, List<GroupModel> groups})>
      fetchUserGroupsStrict() async {
    calls++;
    await gate.future;
    return (succeeded: true, groups: const <GroupModel>[]);
  }

  @override
  Future<void> cacheUser(UserModel user) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const group = GroupModel(
    id: 50,
    name: 'Deep Focus',
    category: 'Study',
    dailyGoalHours: 6,
    membersCount: 3,
    maxCapacity: 20,
    isPrivate: false,
    leaderName: 'Me',
    leaderUserId: 1,
  );

  const meUser = UserModel(
    id: 1,
    name: 'Me',
    email: 'me@example.com',
    studiconId: 77,
    jwtToken: 'tok',
  );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('Bug 1A: mid-session disconnect enqueues uncredited slice when reload/info reports is=false', () async {
    final prefs = await SharedPreferences.getInstance();
    final timerRepo = _Phase5TimerRepository();
    final subjectRepo = _Phase5SubjectRepository(initialTodayMs: 60000);
    final syncRepo = OfflineSyncRepository(
      timerRepository: timerRepo,
      prefs: prefs,
    );
    final store = TimerSessionStore(prefs: prefs);
    var syncRequested = 0;

    final notifier = TimerNotifier(
      timerRepository: timerRepo,
      subjectRepository: subjectRepo,
      offlineSyncRepository: syncRepo,
      sessionStore: store,
      onRequestSync: () => syncRequested++,
    );
    addTearDown(notifier.dispose);
    await notifier.ready;
    await notifier.loadSubjects();

    await notifier.startStudy();
    notifier.markConnectionLost();
    await Future<void>.delayed(const Duration(milliseconds: 10));

    // Persist flag check
    expect((await store.load())?.disconnectedDuringSession, isTrue);

    // Simulate 5 minutes offline study on top of 1 minute online total (6m total).
    notifier.state = notifier.state.copyWith(
      sessionStartAt: DateTime.now().subtract(const Duration(minutes: 5)),
      sessionElapsedMs: 300000,
      todayTotalMs: 360000,
    );

    // Server closed the session and only recorded 60s (1m).
    timerRepo.reloadPayload = {
      's': true,
      'p': {'is': false},
      'dl': {'sm': 60000, 'ad': 0},
    };
    await notifier.reconcileWithServer();

    expect(notifier.state.isRunning, isFalse);
    expect(notifier.state.todayTotalMs, 360000);
    expect(syncRequested, 1);

    final pending = await syncRepo.getPendingSessions();
    expect(pending, hasLength(1));
    expect(pending.first.serverStarted, isFalse);
    expect(pending.first.studyMs, 300000);
  });

  test('Bug 1B & B-1: pauseStudy after disconnect enqueues shortfall via /study/add and tolerates Map<dynamic, dynamic>', () async {
    final prefs = await SharedPreferences.getInstance();
    final timerRepo = _Phase5TimerRepository();
    final subjectRepo = _Phase5SubjectRepository(initialTodayMs: 60000);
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
    notifier.markConnectionLost();

    notifier.state = notifier.state.copyWith(
      sessionStartAt: DateTime.now().subtract(const Duration(minutes: 6)),
      sessionElapsedMs: 360000,
      todayTotalMs: 420000,
    );

    // Server accepts /study/stop with Map<dynamic, dynamic> dl crediting only 60s.
    timerRepo.stopResult = StudySubmitResult.success({
      's': true,
      'dl': <dynamic, dynamic>{'sm': 120000, 'ad': 0},
    });
    await notifier.pauseStudy();

    expect(notifier.state.isPaused, isTrue);
    expect(notifier.state.todayTotalMs, 420000);
    expect(syncRequested, 1);

    final pending = await syncRepo.getPendingSessions();
    expect(pending, hasLength(1));
    expect(pending.first.serverStarted, isFalse);
    expect(pending.first.studyMs, 300000);
  });

  test('B-14: rapid resume during in-flight /study/stop preserves active session total', () async {
    final prefs = await SharedPreferences.getInstance();
    final timerRepo = _Phase5TimerRepository()
      ..stopGate = Completer<StudySubmitResult>();
    final subjectRepo = _Phase5SubjectRepository(initialTodayMs: 60000);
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

    await notifier.startStudy();
    notifier.state = notifier.state.copyWith(
      sessionElapsedMs: 120000,
      todayTotalMs: 180000,
    );

    final pauseFuture = notifier.pauseStudy();
    await notifier.startStudy();
    notifier.state = notifier.state.copyWith(
      sessionElapsedMs: 130000,
      todayTotalMs: 190000,
    );

    timerRepo.stopGate!.complete(
      const StudySubmitResult.success({'s': true, 'dl': {'sm': 180000}}),
    );
    await pauseFuture;

    expect(notifier.state.isRunning, isTrue);
    expect(notifier.state.sessionElapsedMs, 130000);
    expect(notifier.state.todayTotalMs, greaterThanOrEqualTo(190000));
  });

  test('B-3: OfflineSyncRepository returns transient error when reload/info is null during dedup check', () async {
    final prefs = await SharedPreferences.getInstance();
    final timerRepo = _Phase5TimerRepository()
      ..reloadPayload = null
      ..stopResult = const StudySubmitResult.permanentRejection(
        code: '400',
        message: 'No active session',
      );
    final syncRepo = OfflineSyncRepository(
      timerRepository: timerRepo,
      prefs: prefs,
    );

    final t0 = DateTime.utc(2026, 12, 1, 10, 0);
    await syncRepo.enqueueSession(
      subjectId: 1,
      subjectTitle: 'Math',
      startAt: t0,
      stopAt: t0.add(const Duration(minutes: 20)),
      studyMs: 1200000,
      serverStarted: true,
    );

    final res = await syncRepo.syncAllPending();
    expect(res.hitTransientError, isTrue);
    expect(res.lastErrorCode, 'DEDUP_CHECK_FAILED');
    expect(res.remaining, 1);
  });

  test('Bug 2 & 4: GroupMemberModel sums dl.sm + dl.ad, prioritizes sd over pv, and parses offset-less timestamps as UTC', () {
    final member = GroupMemberModel.fromJson({
      'ud': 42,
      'pv': 24,
      'sd': 377,
      'dl': {
        'is': true,
        'ia': false,
        'sm': 3600000,
        'ad': 1800000,
        'st': '2026-12-01T10:00:00',
      },
    });

    expect(member.studiconId, 377);
    expect(member.studyMs, 5400000);
    expect(member.sessionStartedAt!.isUtc, isTrue);
    expect(
      member.effectiveStudyMs(DateTime.utc(2026, 12, 1, 10, 30)),
      7200000,
    );

    final defaultNameMember = GroupMemberModel.fromJson({'ud': 9});
    expect(defaultNameMember.name, 'Member');
  });

  test('B-7: AuthNotifier.refreshUserGroups coalesces concurrent calls', () async {
    final repo = _SlowAuthRepo();
    final auth = AuthNotifier(repo)..state = const AuthState(user: meUser);

    final f1 = auth.refreshUserGroups();
    final f2 = auth.refreshUserGroups();
    repo.gate.complete();
    await Future.wait([f1, f2]);

    expect(repo.calls, 1);
    await auth.refreshUserGroups();
    expect(repo.calls, 1); // Within 1.5s success debounce window
  });

  test('B-9: TimerNotifier reverts delete/update/archive when repository returns false', () async {
    final timerRepo = _Phase5TimerRepository();
    final subjectRepo = _Phase5SubjectRepository()..failMutations = true;
    final notifier = TimerNotifier(
      timerRepository: timerRepo,
      subjectRepository: subjectRepo,
    );
    addTearDown(notifier.dispose);
    await notifier.ready;
    await notifier.loadSubjects();

    await notifier.deleteSubject(1);
    expect(notifier.state.subjects, hasLength(1));
    expect(notifier.state.lastError, contains('Failed to delete'));

    await notifier.updateSubject(
      const SubjectModel(id: 1, title: 'Renamed', colorInt: 0xFF1A6BFF),
    );
    expect(notifier.state.subjects.first.title, 'Math');
    expect(notifier.state.lastError, contains('Failed to update'));

    await notifier.archiveSubject(1, true);
    expect(notifier.state.subjects.first.isArchived, isFalse);
    expect(notifier.state.lastError, contains('Failed to archive'));
  });

  testWidgets('Bug 2, 3, 4 & B-6: GroupDetailScreen shows cumulative own total, live sorting, updated pose, and hides own Shake', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final now = DateTime.now();
    final members = [
      // Studying 3h live with dl.sm = 0 (must sort ABOVE 1h finished peer!).
      GroupMemberModel(
        userId: 2,
        name: 'Live Marathoner',
        studiconId: 20,
        isStudying: true,
        studyMs: 0,
        sessionStartedAt: now.subtract(const Duration(hours: 3)),
        hasCustomAvatar: false,
      ),
      GroupMemberModel(
        userId: 3,
        name: 'Short Finished',
        studiconId: 30,
        isStudying: true,
        studyMs: 3600000,
        hasCustomAvatar: false,
      ),
      // Own card: server stale studyMs = 0, local timer has 2h cumulative!
      const GroupMemberModel(
        userId: 1,
        name: 'Me',
        studiconId: 77,
        isStudying: false,
        studyMs: 0,
        hasCustomAvatar: false,
      ),
    ];

    final manualTimer = _ManualTimerNotifier(
      timerRepository: _Phase5TimerRepository(),
      subjectRepository: _Phase5SubjectRepository(),
    );

    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          groupRepositoryProvider.overrideWithValue(_StaticGroupRepo(members)),
          timerNotifierProvider.overrideWith((_) => manualTimer),
          authStateProvider.overrideWith(
            (_) => AuthNotifier(_SlowAuthRepo())
              ..state = const AuthState(user: meUser),
          ),
          settingsNotifierProvider.overrideWith(
            (_) => SettingsNotifier(SettingsRepository()),
          ),
          appTranslationProvider.overrideWith(
            (ref) => AppTranslationNotifier(ref)
              ..state = const AppTranslation(languageCode: 'en'),
          ),
        ],
        child: const MaterialApp(
          home: GroupDetailScreen(group: group),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Set 2h cumulative idle locally on own card: hides Shake button and shows 2h 0m.
    manualTimer.setTimerState(
      const TimerState(
        isRunning: false,
        isPaused: false,
        todayTotalMs: 7200000,
      ),
    );
    await tester.pump();

    expect(find.textContaining('2h 0m'), findsOneWidget);
    expect(find.textContaining('Shake'), findsNothing);

    // Live Marathoner (3h live) must appear BEFORE Short Finished (1h static).
    final liveY = tester.getTopLeft(find.byKey(const ValueKey('group-member-2'))).dx;
    final shortY = tester.getTopLeft(find.byKey(const ValueKey('group-member-3'))).dx;
    expect(liveY, lessThan(shortY));

    // Verify Live Marathoner avatar pose escalated to sweat3 (>= 3h live!).
    final marathonAvatar = tester.widget<StudiconAvatar>(
      find.descendant(
        of: find.byKey(const ValueKey('group-member-2')),
        matching: find.byType(StudiconAvatar),
      ),
    );
    expect(marathonAvatar.pose, StudiconPose.sweat3);

    // Start a new session locally with 2h already logged: own card immediately
    // moves into Studying Now and ticks from 2:00:05 (NOT 00:05!).
    manualTimer.setTimerState(
      TimerState(
        isRunning: true,
        isPaused: false,
        sessionStartAt: DateTime.now().subtract(const Duration(seconds: 5)),
        todayTotalMs: 7205000,
        sessionElapsedMs: 5000,
      ),
    );
    await tester.pump();

    expect(find.text('Studying Now (3)'), findsOneWidget);
    final ownTimer = tester.widget<MemberLiveTimer>(
      find.descendant(
        of: find.byKey(const ValueKey('group-member-1')),
        matching: find.byType(MemberLiveTimer),
      ),
    );
    expect(ownTimer.baseMs, closeTo(7200000, 1500));

    final ownAvatar = tester.widget<StudiconAvatar>(
      find.descendant(
        of: find.byKey(const ValueKey('group-member-1')),
        matching: find.byType(StudiconAvatar),
      ),
    );
    expect(ownAvatar.pose, StudiconPose.sweat2);
  });

  testWidgets('Bug 4 & B-8: ProfileScreen and MemberSheet update Studicon pose from live studyMs', (tester) async {
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final profileTimer = _ManualTimerNotifier(
      timerRepository: _Phase5TimerRepository(),
      subjectRepository: _Phase5SubjectRepository(),
    )..setTimerState(
        const TimerState(
          isRunning: true,
          isPaused: false,
          todayTotalMs: 14400000, // 4h -> smoke1
          dailyGoalMinutes: 360,
        ),
      );

    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          timerNotifierProvider.overrideWith((_) => profileTimer),
          authStateProvider.overrideWith(
            (_) => AuthNotifier(_SlowAuthRepo())
              ..state = const AuthState(user: meUser),
          ),
          settingsNotifierProvider.overrideWith(
            (_) => SettingsNotifier(SettingsRepository()),
          ),
          appTranslationProvider.overrideWith(
            (ref) => AppTranslationNotifier(ref)
              ..state = const AppTranslation(languageCode: 'en'),
          ),
        ],
        child: const MaterialApp(home: ProfileScreen()),
      ),
    );
    await tester.pump();

    final profileAvatar =
        tester.widget<StudiconAvatar>(find.byType(StudiconAvatar));
    expect(profileAvatar.pose, StudiconPose.smoke1);
    expect(profileAvatar.isStudying, isTrue);

    // MemberSheet with long subject name does not overflow and uses live elapsed pose.
    final longMember = GroupMemberModel(
      userId: 5,
      name: 'Peer',
      studiconId: 55,
      isStudying: true,
      studyMs: 0,
      sessionStartedAt: DateTime.now().subtract(const Duration(hours: 2)),
      hasCustomAvatar: false,
      currentSubject: 'Extremely Long Quantum Electrodynamics Lecture Name',
      subjectColor: 0xFFFF7700,
    );

    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          groupRepositoryProvider
              .overrideWithValue(_StaticGroupRepo([longMember])),
          authStateProvider.overrideWith(
            (_) => AuthNotifier(_SlowAuthRepo())
              ..state = const AuthState(user: meUser),
          ),
          settingsNotifierProvider.overrideWith(
            (_) => SettingsNotifier(SettingsRepository()),
          ),
          appTranslationProvider.overrideWith(
            (ref) => AppTranslationNotifier(ref)
              ..state = const AppTranslation(languageCode: 'en'),
          ),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: MemberSheet(groupId: 50, member: longMember),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(tester.takeException(), isNull);
    final sheetAvatar =
        tester.widget<StudiconAvatar>(find.byType(StudiconAvatar));
    expect(sheetAvatar.pose, StudiconPose.sweat2);
  });

  testWidgets('B-2: TimerScreen PAUSE button uses dark foreground text on bright resting yellow', (tester) async {
    tester.view.physicalSize = const Size(820, 560);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final timer = _ManualTimerNotifier(
      timerRepository: _Phase5TimerRepository(),
      subjectRepository: _Phase5SubjectRepository(),
    )..setTimerState(
        const TimerState(
          isRunning: true,
          isPaused: false,
          currentSubject: SubjectModel(
            id: 1,
            title: 'Math',
            colorInt: 0xFFF5D800,
          ),
          subjects: [
            SubjectModel(id: 1, title: 'Math', colorInt: 0xFFF5D800),
          ],
          todayTotalMs: 5000,
          sessionElapsedMs: 5000,
        ),
      );

    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          timerNotifierProvider.overrideWith((_) => timer),
          appTranslationProvider.overrideWith(
            (ref) => AppTranslationNotifier(ref)
              ..state = const AppTranslation(languageCode: 'en'),
          ),
        ],
        child: const MaterialApp(home: TimerScreen()),
      ),
    );
    await tester.pump();

    final pauseText = tester.widget<Text>(find.text('PAUSE'));
    expect(
      ThemeData.estimateBrightnessForColor(AppColors.resting),
      Brightness.light,
    );
    expect(pauseText.style?.color, const Color(0xFF14121B));
  });
}
