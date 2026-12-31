import 'package:desky/core/localization/app_translation.dart';
import 'package:desky/core/network/app_freshness_coordinator.dart';
import 'package:desky/core/network/connection_controller.dart';
import 'package:desky/data/models/group_member_model.dart';
import 'package:desky/data/models/group_model.dart';
import 'package:desky/data/models/subject_model.dart';
import 'package:desky/data/models/user_model.dart';
import 'package:desky/data/repositories/auth_repository.dart';
import 'package:desky/data/repositories/group_repository.dart';
import 'package:desky/data/repositories/rank_repository.dart';
import 'package:desky/data/repositories/subject_repository.dart';
import 'package:desky/data/repositories/timer_repository.dart';
import 'package:desky/features/auth/auth_notifier.dart';
import 'package:desky/features/groups/group_detail_screen.dart';
import 'package:desky/features/groups/groups_screen.dart';
import 'package:desky/features/ranks/ranks_screen.dart';
import 'package:desky/features/timer/timer_notifier.dart';
import 'package:desky/shared/widgets/app_shell.dart';
import 'package:desky/shared/widgets/offline_section_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _ManualConnectionController extends ConnectionController {
  _ManualConnectionController({ConnectionStatus initial = ConnectionStatus.online})
      : super(backoffSteps: const [Duration(hours: 1)]) {
    if (initial == ConnectionStatus.offline) {
      reportOffline('Offline');
    } else if (initial == ConnectionStatus.sessionExpired) {
      reportSessionExpired('Expired');
    }
  }
}

class _FakeAuthRepository extends AuthRepository {
  ({bool succeeded, List<GroupModel> groups}) nextResult =
      (succeeded: true, groups: const []);
  int fetchCalls = 0;

  @override
  Future<({bool succeeded, List<GroupModel> groups})>
      fetchUserGroupsStrict() async {
    fetchCalls++;
    return nextResult;
  }

  @override
  Future<void> cacheUser(UserModel user) async {}
}

class _TrackingAuthNotifier extends AuthNotifier {
  int refreshCalls = 0;

  _TrackingAuthNotifier(UserModel user) : super(_FakeAuthRepository()) {
    state = AuthState(user: user);
  }

  @override
  Future<void> refreshUserGroups() async {
    refreshCalls++;
  }
}

class _FlakyGroupRepository extends GroupRepository {
  bool fail = false;
  int memberCalls = 0;
  int rankCalls = 0;
  final List<GroupMemberModel> members;

  _FlakyGroupRepository(this.members);

  @override
  Future<GroupListResult> fetchMembersResult(
    int groupId, {
    int countryId = 23,
    int version = 810041,
  }) async {
    memberCalls++;
    if (fail) {
      return (
        items: const <GroupMemberModel>[],
        succeeded: false,
        isAuthError: false,
      );
    }
    return (items: members, succeeded: true, isAuthError: false);
  }

  @override
  Future<GroupListResult> fetchGroupRanksResult(
    int groupId, {
    String period = 'week',
    int countryId = 23,
    int categoryId = 0,
    DateTime? referenceDate,
  }) async {
    rankCalls++;
    if (fail) {
      return (
        items: const <GroupMemberModel>[],
        succeeded: false,
        isAuthError: false,
      );
    }
    return (items: members, succeeded: true, isAuthError: false);
  }
}

class _CachingRankRepository extends RankRepository {
  int calls = 0;
  bool fail = false;
  final Map<String, dynamic> payload;

  _CachingRankRepository(this.payload);

  @override
  Future<({Map<String, dynamic> data, bool succeeded})> fetchUserStatsResult({
    required int userId,
    required String startDate,
    required String endDate,
  }) async {
    calls++;
    if (fail) {
      return (
        data: <String, dynamic>{'ls': [], 'ss': []},
        succeeded: false,
      );
    }
    return (data: payload, succeeded: true);
  }
}

class _ReloadTimerRepository extends TimerRepository {
  Map<String, dynamic>? reloadPayload;
  Map<String, dynamic>? dailyLogPayload;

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
      dailyLogPayload;
}

class _CountingSubjectRepository extends SubjectRepository {
  int fetchCalls = 0;
  int todayTotalMs = 0;

  @override
  Future<SubjectFetchResult> fetchSubjectsData({
    String language = 'en',
    String timezone = 'UTC',
    int version = 810041,
  }) async {
    fetchCalls++;
    return SubjectFetchResult(
      subjects: [
        SubjectModel(
          id: 1,
          title: 'Math',
          colorInt: 4292557552,
          studyMs: todayTotalMs,
        ),
      ],
      todayTotalMs: todayTotalMs,
    );
  }
}

class _ManualTimerNotifier extends TimerNotifier {
  _ManualTimerNotifier({
    required super.timerRepository,
    required super.subjectRepository,
  });

  void bumpServerSyncAt() {
    state = state.copyWith(lastServerSyncAt: DateTime.now());
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const userWithGroup = UserModel(
    id: 1,
    name: 'Test User',
    email: 't@example.com',
    studiconId: 5,
    jwtToken: 'tok',
    userGroups: [
      GroupModel(
        id: 101,
        name: 'Focus Squad',
        category: 'Study',
        dailyGoalHours: 4,
        membersCount: 2,
        maxCapacity: 20,
        isPrivate: false,
        leaderName: 'Test User',
      ),
    ],
  );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('AppShell shows slim status banners for offline and sessionExpired at 440x460', (tester) async {
    tester.view.physicalSize = const Size(440, 460);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final conn = _ManualConnectionController();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          connectionControllerProvider.overrideWith((_) => conn),
          appTranslationProvider.overrideWith(
            (ref) => AppTranslationNotifier(ref)
              ..state = const AppTranslation(languageCode: 'en'),
          ),
        ],
        child: const MaterialApp(
          home: AppShell(
            currentRoute: '/home',
            child: Center(child: Text('Body')),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byKey(const ValueKey('app-connection-banner')), findsNothing);

    conn.reportOffline('No network');
    await tester.pump();
    expect(find.byKey(const ValueKey('app-connection-banner')), findsOneWidget);
    expect(find.textContaining('Offline'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(tester.takeException(), isNull);

    conn.reportSessionExpired('Expired');
    await tester.pump();
    expect(find.textContaining('Session expired'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GroupsScreen and RanksScreen gate on OfflineSectionView and auto-load on reconnect', (tester) async {
    tester.view.physicalSize = const Size(1000, 700);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final conn = _ManualConnectionController(initial: ConnectionStatus.offline);
    final auth = _TrackingAuthNotifier(userWithGroup);
    final rankRepo = _CachingRankRepository(const {'s': true, 'ls': [], 'ss': []});

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          connectionControllerProvider.overrideWith((_) => conn),
          authStateProvider.overrideWith((_) => auth),
          rankRepositoryProvider.overrideWithValue(rankRepo),
          appTranslationProvider.overrideWith(
            (ref) => AppTranslationNotifier(ref)
              ..state = const AppTranslation(languageCode: 'en'),
          ),
        ],
        child: const MaterialApp(
          home: Column(
            children: [
              Expanded(child: GroupsScreen()),
              Expanded(child: RanksScreen()),
            ],
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(OfflineSectionView), findsNWidgets(2));
    expect(auth.refreshCalls, 0);
    expect(rankRepo.calls, 0);

    conn.reportOnline();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(OfflineSectionView), findsNothing);
    expect(auth.refreshCalls, 1);
    expect(rankRepo.calls, 1);
  });

  test('AuthNotifier.refreshUserGroups clears last group on genuine empty response and preserves on error', () async {
    final repo = _FakeAuthRepository();
    final notifier = AuthNotifier(repo)..state = const AuthState(user: userWithGroup);

    // Failure keeps existing cached group.
    repo.nextResult = (succeeded: false, groups: const []);
    await notifier.refreshUserGroups();
    expect(notifier.state.user!.userGroups, hasLength(1));

    // Genuine s:true with gs:[] clears userGroups.
    repo.nextResult = (succeeded: true, groups: const []);
    await notifier.refreshUserGroups();
    expect(notifier.state.user!.userGroups, isEmpty);
  });

  testWidgets('GroupDetailScreen preserves data on transient fetch error and refreshes on lastServerSyncAt', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final members = [
      const GroupMemberModel(
        userId: 2,
        name: 'Alice',
        studiconId: 5,
        isStudying: true,
        studyMs: 3600000,
        hasCustomAvatar: false,
      ),
    ];
    final groupRepo = _FlakyGroupRepository(members);
    final timerNotifier = _ManualTimerNotifier(
      timerRepository: _ReloadTimerRepository(),
      subjectRepository: _CountingSubjectRepository(),
    );
    addTearDown(timerNotifier.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          groupRepositoryProvider.overrideWithValue(groupRepo),
          timerNotifierProvider.overrideWith((_) => timerNotifier),
          authStateProvider.overrideWith(
            (_) => _TrackingAuthNotifier(userWithGroup),
          ),
          appTranslationProvider.overrideWith(
            (ref) => AppTranslationNotifier(ref)
              ..state = const AppTranslation(languageCode: 'en'),
          ),
        ],
        child: MaterialApp(
          home: GroupDetailScreen(group: userWithGroup.userGroups.first),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Alice'), findsOneWidget);
    final initialMemberCalls = groupRepo.memberCalls;
    final initialRankCalls = groupRepo.rankCalls;

    // Transient failure must NOT wipe Alice out of the grid.
    groupRepo.fail = true;
    timerNotifier.bumpServerSyncAt();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(groupRepo.memberCalls, greaterThan(initialMemberCalls));
    expect(groupRepo.rankCalls, greaterThan(initialRankCalls));
    expect(find.text('Alice'), findsOneWidget);
    expect(find.text("Couldn't refresh"), findsOneWidget);
  });

  testWidgets('RanksScreen caches quarter across month switches and refreshes on lastServerSyncAt', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final now = DateTime.now();
    final todayStr =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final rankRepo = _CachingRankRepository({
      's': true,
      'ls': [
        {'dt': todayStr, 'sm': 3600000},
      ],
      'ss': [],
    });
    final timerNotifier = _ManualTimerNotifier(
      timerRepository: _ReloadTimerRepository(),
      subjectRepository: _CountingSubjectRepository(),
    );
    addTearDown(timerNotifier.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          rankRepositoryProvider.overrideWithValue(rankRepo),
          timerNotifierProvider.overrideWith((_) => timerNotifier),
          authStateProvider.overrideWith(
            (_) => _TrackingAuthNotifier(userWithGroup),
          ),
          appTranslationProvider.overrideWith(
            (ref) => AppTranslationNotifier(ref)
              ..state = const AppTranslation(languageCode: 'en'),
          ),
        ],
        child: const MaterialApp(home: RanksScreen()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(rankRepo.calls, 1);
    expect(find.text('1h 0m'), findsOneWidget);

    // Move back into previous quarter, then forward back to cached current quarter.
    int stepsBack = 0;
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byIcon(Icons.chevron_left));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      stepsBack++;
      if (rankRepo.calls == 2) break;
    }
    expect(rankRepo.calls, 2);

    for (var i = 0; i < stepsBack; i++) {
      await tester.tap(find.byIcon(Icons.chevron_right));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(rankRepo.calls, 2);

    // Refresh after server sync updates the current quarter silently.
    timerNotifier.bumpServerSyncAt();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(rankRepo.calls, 3);
  });

  test('TimerNotifier.reconcileWithServer uses reload/info for active and completed mobile sessions', () async {
    final timerRepo = _ReloadTimerRepository();
    final subjectRepo = _CountingSubjectRepository();
    final notifier = TimerNotifier(
      timerRepository: timerRepo,
      subjectRepository: subjectRepo,
    );
    addTearDown(notifier.dispose);
    await notifier.ready;
    final initialSubjectFetches = subjectRepo.fetchCalls;

    // 1. Completed mobile session while idle -> updates todayTotalMs and reloads subjects.
    subjectRepo.todayTotalMs = 1800000;
    timerRepo.reloadPayload = {
      's': true,
      'p': {'is': false, 'tm': 1800000},
      'dl': {'sm': 1200000, 'ad': 600000},
    };
    await notifier.reconcileWithServer();
    expect(subjectRepo.fetchCalls, greaterThan(initialSubjectFetches));
    expect(notifier.state.todayTotalMs, 1800000);

    // 2. Active mobile session while paused locally -> must NOT overwrite paused state.
    notifier.state = notifier.state.copyWith(isRunning: false, isPaused: true);
    timerRepo.reloadPayload = {
      's': true,
      'p': {
        'is': true,
        'st': DateTime.now().subtract(const Duration(minutes: 5)).toIso8601String(),
        'sb': 'Math',
      },
      'dl': {'sm': 1200000, 'ad': 600000},
    };
    await notifier.reconcileWithServer();
    expect(notifier.state.isPaused, isTrue);
    expect(notifier.state.isRunning, isFalse);

    // 3. Active mobile session while idle -> adopts session and preserves prior server total.
    notifier.state = notifier.state.copyWith(isRunning: false, isPaused: false);
    await notifier.reconcileWithServer();
    expect(notifier.state.isRunning, isTrue);
    expect(notifier.state.todayTotalMs, greaterThan(1800000));

    // 4. Falls back to fetchDailyLog when fetchReloadInfo returns null.
    timerRepo.reloadPayload = null;
    timerRepo.dailyLogPayload = {
      's': true,
      'dl': {
        'is': false,
        'sp': DateTime.now().add(const Duration(minutes: 1)).toIso8601String(),
      },
    };
    await notifier.reconcileWithServer();
    expect(notifier.state.isRunning, isFalse);
  });

  test('AppFreshnessCoordinator runs ordered refresh and skips when sessionExpired', () async {
    final steps = <String>[];
    var status = ConnectionStatus.offline;
    var pending = 1;

    final coordinator = AppFreshnessCoordinator(
      isAuthenticated: () => true,
      getConnectionStatus: () => status,
      probeNow: () async {
        steps.add('probe');
        status = ConnectionStatus.online;
        return true;
      },
      getPendingCount: () => pending,
      drainSync: () async {
        steps.add('drain');
        pending = 0;
      },
      reconcileTimer: () async => steps.add('reconcile'),
      loadTimerSubjects: () async => steps.add('subjects'),
      bumpTick: () => steps.add('tick'),
      debounce: const Duration(seconds: 10),
    );

    final ok = await coordinator.refreshAll(triggeredByReconnect: true);
    expect(ok, isTrue);
    expect(steps, ['probe', 'drain', 'reconcile', 'subjects', 'tick']);

    // Debounced on rapid non-reconnect resume.
    steps.clear();
    final debounced = await coordinator.refreshAll(triggeredByReconnect: false);
    expect(debounced, isFalse);
    expect(steps, isEmpty);

    // Skips cleanly when sessionExpired.
    status = ConnectionStatus.sessionExpired;
    final expired = await coordinator.refreshAll(triggeredByReconnect: true);
    expect(expired, isFalse);
    expect(steps, isEmpty);
  });
}
