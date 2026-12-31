import 'dart:async';
import 'dart:convert';

import 'package:desky/core/api/api_client.dart';
import 'package:desky/core/localization/app_translation.dart';
import 'package:desky/data/models/country_model.dart';
import 'package:desky/data/models/group_member_model.dart';
import 'package:desky/data/models/group_model.dart';
import 'package:desky/data/models/offline_session_model.dart';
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
import 'package:desky/features/profile/profile_screen.dart';
import 'package:desky/features/settings/settings_notifier.dart';
import 'package:desky/features/timer/offline_sync_notifier.dart';
import 'package:desky/features/timer/timer_notifier.dart';
import 'package:desky/features/timer/timer_screen.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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

class _NoopAuthNotifier extends AuthNotifier {
  _NoopAuthNotifier(UserModel? user) : super(AuthRepository()) {
    state = AuthState(user: user);
  }

  void setUser(UserModel? user) {
    state = AuthState(user: user);
  }
}

class _FakeGroupRepo extends GroupRepository {
  @override
  Future<GroupListResult> fetchMembersResult(
    int groupId, {
    int countryId = 23,
    int version = 810041,
  }) async =>
      (
        items: const [
          GroupMemberModel(
            userId: 1,
            name: 'Alice',
            studiconId: 5,
            isStudying: true,
            studyMs: 3600000,
            hasCustomAvatar: false,
          ),
        ],
        succeeded: true,
        isAuthError: false,
      );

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
      (
        items: const [
          GroupMemberModel(
            userId: 1,
            name: 'Alice',
            studiconId: 5,
            isStudying: false,
            studyMs: 45000000,
            hasCustomAvatar: false,
          ),
        ],
        succeeded: true,
        isAuthError: false,
      );
}

class _GatedAttentionSyncRepo extends OfflineSyncRepository {
  _GatedAttentionSyncRepo({required super.prefs})
      : super(timerRepository: TimerRepository());

  final List<bool> calls = [];
  final Completer<void> firstStarted = Completer<void>();
  final Completer<void> releaseFirst = Completer<void>();

  @override
  Future<List<OfflineSessionModel>> getPendingSessions({int? userId}) async => [
        OfflineSessionModel(
          id: 'att-1',
          subjectId: 1,
          subjectTitle: 'History',
          startAt: DateTime(2026, 8, 9, 10),
          stopAt: DateTime(2026, 8, 9, 10, 30),
          studyMs: 1800000,
          createdAt: DateTime(2026, 8, 9, 10, 30),
          needsAttention: true,
          lastError: 'Temporary error',
        ),
      ];

  @override
  Future<SyncResult> syncAllPending({
    bool includeNeedsAttention = false,
    int? userId,
  }) async {
    calls.add(includeNeedsAttention);
    if (calls.length == 1) {
      if (!firstStarted.isCompleted) firstStarted.complete();
      await releaseFirst.future;
      return const SyncResult(
        totalSynced: 0,
        totalFailed: 0,
        remaining: 1,
        needsAttentionCount: 1,
      );
    }
    return const SyncResult(
      totalSynced: 1,
      totalFailed: 0,
      remaining: 0,
    );
  }
}

class _NoopSubjectRepo extends SubjectRepository {
  @override
  Future<SubjectFetchResult> fetchSubjectsData({
    String language = 'en',
    String timezone = 'UTC',
    int version = 1,
    Duration? gmtOffset,
  }) async =>
      const SubjectFetchResult(subjects: [], todayTotalMs: 0);
}

class _NoopTimerRepo extends TimerRepository {
  @override
  Future<Map<String, dynamic>?> fetchReloadInfo({
    bool includeSubjects = false,
    String language = 'en',
    String timezone = 'America/Sao_Paulo',
    int version = 810041,
  }) async =>
      null;

  @override
  Future<Map<String, dynamic>?> fetchDailyLog(
    DateTime date, {
    Duration? gmtOffset,
    int resetHour = 5,
  }) async =>
      null;
}

class _PausedTimerNotifier extends TimerNotifier {
  _PausedTimerNotifier()
      : super(
          timerRepository: _NoopTimerRepo(),
          subjectRepository: _NoopSubjectRepo(),
        ) {
    state = state.copyWith(
      isRunning: false,
      isPaused: true,
      sessionElapsedMs: 125000, // 00:02:05
      sessionRestMs: 15000, // 00:00:15
      currentSubject: const SubjectModel(
        id: 1,
        title: 'Math',
        colorInt: 0xFF1A6BFF,
      ),
      subjects: const [
        SubjectModel(id: 1, title: 'Math', colorInt: 0xFF1A6BFF),
      ],
    );
  }

  @override
  Future<void> loadSubjects() async {}

  @override
  Future<void> reconcileWithServer() async {}
}

class _NoNetworkSettingsNotifier extends SettingsNotifier {
  _NoNetworkSettingsNotifier(
    super.repository, {
    bool? showRestTime,
    bool withCategories = false,
  }) {
    if (showRestTime != null || withCategories) {
      state = state.copyWith(
        showRestTime: showRestTime,
        countryCategories: withCategories
            ? SettingsRepository.defaultFallbackCategories
            : null,
      );
    }
  }

  @override
  Future<void> init() async {}

  @override
  Future<void> loadCategories({int? countryId, String? language}) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('manual dayResetHour survives restart while selecting country clears override without erasing saved hour', () async {
    final prefs = await SharedPreferences.getInstance();
    final repo = SettingsRepository(prefs: prefs);
    final firstSession = SettingsNotifier(repo);
    addTearDown(firstSession.dispose);
    await firstSession.init();

    // User manually sets 3 AM on Brazil (whose country startTime is 5 AM).
    await firstSession.setDayResetHour(3);
    expect(prefs.getInt(SettingsRepository.keyDayResetHour), 3);
    expect(prefs.getBool(SettingsRepository.keyDayResetHourManualOverride), isTrue);

    // Simulated restart: both synchronous state and init() preserve 3 AM.
    final restarted = SettingsNotifier(SettingsRepository(prefs: prefs));
    addTearDown(restarted.dispose);
    expect(restarted.state.dayResetHour, 3);
    await restarted.init();
    expect(restarted.state.dayResetHour, 3);

    // Selecting a country with startTime clears override and applies country's startHour
    // without erasing the saved manual preference (3).
    const sriLanka = CountryModel(
      id: 111,
      name: 'SRI LANKA',
      code: 'LK',
      timezone: 'Asia/Colombo',
      continent: 'Asia',
      gmtOffset: 5.5,
      startTime: '12 AM',
    );
    await restarted.selectCountry(sriLanka);
    expect(restarted.state.dayResetHour, 0);
    expect(prefs.getBool(SettingsRepository.keyDayResetHourManualOverride), isFalse);
    expect(prefs.getInt(SettingsRepository.keyDayResetHour), 3);
  });

  test('synchronous SettingsRepository hydration boots directly with Iran GMT+03:30', () async {
    final prefs = await SharedPreferences.getInstance();
    const iran = CountryModel(
      id: 21,
      name: 'IRAN',
      code: 'IR',
      timezone: 'Asia/Tehran',
      continent: 'Middle East',
      gmtOffset: 3.5,
      startTime: '5 AM',
    );
    final repo = SettingsRepository(prefs: prefs);
    await repo.saveCountry(iran);
    await repo.saveShowRestTime(false);

    // Before init() settles, SettingsNotifier already reflects Iran + showRestTime: false.
    final notifier = SettingsNotifier(SettingsRepository(prefs: prefs));
    addTearDown(notifier.dispose);
    expect(notifier.state.selectedCountry.code, 'IR');
    expect(notifier.state.selectedCountry.id, 21);
    expect(notifier.state.selectedCountry.gmtOffsetDuration, const Duration(hours: 3, minutes: 30));
    expect(notifier.state.showRestTime, isFalse);
  });

  test('OfflineSyncNotifier hides and does not drain queued sessions while logged out', () async {
    final prefs = await SharedPreferences.getInstance();
    var networkCalls = 0;
    final dio = Dio(BaseOptions(validateStatus: (s) => s != null && s < 500));
    dio.httpClientAdapter = _StubAdapter((options) async {
      networkCalls++;
      return _jsonBody({'s': false}, 401);
    });
    final syncRepo = OfflineSyncRepository(
      timerRepository: TimerRepository(apiClient: ApiClient(customDio: dio)),
      prefs: prefs,
    );
    final t0 = DateTime(2026, 8, 9, 10);
    await syncRepo.enqueueSession(
      subjectId: 1,
      subjectTitle: 'UserA-Session',
      startAt: t0,
      stopAt: t0.add(const Duration(minutes: 30)),
      studyMs: 1800000,
      ownerUserId: 1001,
    );

    final auth = _NoopAuthNotifier(null);
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        offlineSyncRepositoryProvider.overrideWithValue(syncRepo),
        authStateProvider.overrideWith((_) => auth),
      ],
    );
    addTearDown(container.dispose);

    final syncNotifier = container.read(offlineSyncNotifierProvider.notifier);
    await syncNotifier.loadPending();
    expect(container.read(offlineSyncNotifierProvider).pendingSessions, isEmpty);

    final res = await syncNotifier.syncNow();
    expect(res.totalSynced, 0);
    expect(networkCalls, 0);
    // Still safely persisted on disk for User A.
    expect(await syncRepo.getPendingSessions(userId: 1001), hasLength(1));

    // When User A signs back in, the session becomes visible.
    auth.setUser(const UserModel(id: 1001, name: 'A', email: 'a@x.com', jwtToken: 'tok'));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(container.read(offlineSyncNotifierProvider).pendingSessions, hasLength(1));
  });

  test('syncNow(includeNeedsAttention: true) awaits active auto-drain then retries attention items', () async {
    final prefs = await SharedPreferences.getInstance();
    final repo = _GatedAttentionSyncRepo(prefs: prefs);
    final notifier = OfflineSyncNotifier(
      repository: repo,
      autoDrainInterval: const Duration(hours: 1),
    );
    addTearDown(notifier.dispose);

    final backgroundDrain = notifier.syncNow(includeNeedsAttention: false);
    await repo.firstStarted.future;

    final manualRetry = notifier.syncNow(includeNeedsAttention: true);
    repo.releaseFirst.complete();

    final results = await Future.wait([backgroundDrain, manualRetry]);
    expect(repo.calls, [false, true]);
    expect(results[0].totalSynced, 0);
    expect(results[1].totalSynced, 1);
  });

  testWidgets('TimerScreen keeps sessionElapsedMs visible while paused when showRestTime is false', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    final settings = _NoNetworkSettingsNotifier(
      SettingsRepository(prefs: prefs),
      showRestTime: false,
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          settingsNotifierProvider.overrideWith((_) => settings),
          timerNotifierProvider.overrideWith((_) => _PausedTimerNotifier()),
          appTranslationProvider.overrideWith(
            (ref) => AppTranslationNotifier(ref)
              ..state = const AppTranslation(languageCode: 'en'),
          ),
        ],
        child: const MaterialApp(home: TimerScreen()),
      ),
    );
    await tester.pump();

    expect(find.byKey(const ValueKey('timer-resting-badge')), findsNothing);
    expect(find.text('00:02:05'), findsOneWidget);
    expect(find.text('00:00:00'), findsNothing);
  });

  testWidgets('GroupDetailScreen Rankings tab and ProfileScreen Category Picker fit at 440x460', (tester) async {
    tester.view.physicalSize = const Size(440, 460);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final prefs = await SharedPreferences.getInstance();
    const user = UserModel(
      id: 1,
      name: 'Test User',
      email: 't@example.com',
      jwtToken: 'tok',
    );
    const group = GroupModel(
      id: 10,
      name: 'Compact Squad',
      category: 'Study',
      dailyGoalHours: 4,
      membersCount: 1,
      maxCapacity: 20,
      isPrivate: false,
      leaderName: 'Test User',
    );

    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('group-detail-440-scope'),
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          settingsNotifierProvider.overrideWith(
            (_) => _NoNetworkSettingsNotifier(SettingsRepository(prefs: prefs)),
          ),
          groupRepositoryProvider.overrideWithValue(_FakeGroupRepo()),
          timerNotifierProvider.overrideWith((_) => _PausedTimerNotifier()),
          authStateProvider.overrideWith((_) => _NoopAuthNotifier(user)),
          appTranslationProvider.overrideWith(
            (ref) => AppTranslationNotifier(ref)
              ..state = const AppTranslation(languageCode: 'en'),
          ),
        ],
        child: const MaterialApp(home: GroupDetailScreen(group: group)),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(find.text('Group Ranking'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('profile-category-440-scope'),
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          settingsNotifierProvider.overrideWith(
            (_) => _NoNetworkSettingsNotifier(
              SettingsRepository(prefs: prefs),
              withCategories: true,
            ),
          ),
          timerNotifierProvider.overrideWith((_) => _PausedTimerNotifier()),
          authStateProvider.overrideWith((_) => _NoopAuthNotifier(user)),
          appTranslationProvider.overrideWith(
            (ref) => AppTranslationNotifier(ref)
              ..state = const AppTranslation(languageCode: 'en'),
          ),
        ],
        child: const MaterialApp(home: ProfileScreen()),
      ),
    );
    await tester.pump();
    await tester.tap(find.byType(ActionChip));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(tester.takeException(), isNull);
  });
}
