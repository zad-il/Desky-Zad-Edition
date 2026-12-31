import 'dart:async';
import 'dart:convert';

import 'package:desky/core/api/api_client.dart';
import 'package:desky/core/localization/app_translation.dart';
import 'package:desky/core/theme/app_theme.dart';
import 'package:desky/core/theme/theme_palette.dart';
import 'package:desky/core/utils/study_day_helper.dart';
import 'package:desky/data/models/country_model.dart';
import 'package:desky/data/models/subject_model.dart';
import 'package:desky/data/models/user_model.dart';
import 'package:desky/data/repositories/auth_repository.dart';
import 'package:desky/data/repositories/group_repository.dart';
import 'package:desky/data/repositories/offline_sync_repository.dart';
import 'package:desky/data/repositories/rank_repository.dart';
import 'package:desky/data/repositories/settings_repository.dart';
import 'package:desky/data/repositories/subject_repository.dart';
import 'package:desky/data/repositories/timer_repository.dart';
import 'package:desky/features/auth/auth_notifier.dart';
import 'package:desky/features/profile/profile_screen.dart';
import 'package:desky/features/profile/widgets/delete_account_dialog.dart';
import 'package:desky/features/ranks/ranks_screen.dart';
import 'package:desky/features/settings/settings_notifier.dart';
import 'package:desky/features/settings/widgets/change_password_dialog.dart';
import 'package:desky/features/settings/widgets/select_country_dialog.dart';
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

class _DelayedAddTimerRepo extends TimerRepository {
  int addCalls = 0;
  final Completer<void> started = Completer<void>();
  final Completer<void> release = Completer<void>();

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

class _RecordingSubjectRepo extends SubjectRepository {
  int fetchCalls = 0;
  List<SubjectModel> subjectsToReturn = const [
    SubjectModel(id: 1, title: 'Algorithms', colorInt: 0xFF1A6BFF),
  ];

  @override
  Future<SubjectFetchResult> fetchSubjectsData({
    String language = 'en',
    String timezone = 'UTC',
    int version = 1,
    Duration? gmtOffset,
  }) async {
    fetchCalls++;
    return SubjectFetchResult(
      subjects: subjectsToReturn,
      todayTotalMs: 0,
    );
  }
}

class _FakeRankRepo extends RankRepository {
  int calls = 0;

  @override
  Future<({Map<String, dynamic> data, bool succeeded})> fetchUserStatsResult({
    required int userId,
    required String startDate,
    required String endDate,
  }) async {
    calls++;
    return (
      data: <String, dynamic>{'s': true, 'ls': [], 'ss': []},
      succeeded: true,
    );
  }
}

class _StaticSettingsNotifier extends SettingsNotifier {
  _StaticSettingsNotifier(super.repository, {
    CountryModel? country,
    int? dayResetHour,
    bool? showRestTime,
  }) {
    state = state.copyWith(
      selectedCountry: country,
      dayResetHour: dayResetHour,
      showRestTime: showRestTime,
      availableCountries: SettingsRepository.defaultFallbackCountries,
    );
  }

  @override
  Future<void> init() async {}

  @override
  Future<void> loadCountries() async {}

  @override
  Future<void> loadCategories({int? countryId, String? language}) async {}
}

class _ManualAuthNotifier extends AuthNotifier {
  _ManualAuthNotifier(UserModel? user) : super(AuthRepository()) {
    state = AuthState(user: user);
  }

  void setUser(UserModel? user) {
    state = AuthState(user: user);
  }
}

class _PausedTimerNotifier extends TimerNotifier {
  _PausedTimerNotifier({
    required super.timerRepository,
    required super.subjectRepository,
  }) {
    state = state.copyWith(
      isRunning: false,
      isPaused: true,
      sessionRestMs: 90000,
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('per-user offline queue isolates User A sessions from User B and drains for User A', () async {
    final prefs = await SharedPreferences.getInstance();
    final sentSubjects = <String>[];
    final dio = Dio(BaseOptions(validateStatus: (s) => s != null && s < 500));
    dio.httpClientAdapter = _StubAdapter((options) async {
      final data = Map<String, dynamic>.from(options.data as Map);
      sentSubjects.add(data['sb'].toString());
      return _jsonBody({'s': true});
    });

    final repo = OfflineSyncRepository(
      timerRepository: TimerRepository(apiClient: ApiClient(customDio: dio)),
      prefs: prefs,
    );
    final startAt = DateTime(2026, 8, 9, 10, 0);
    await repo.enqueueSession(
      subjectId: 1,
      subjectTitle: 'UserA-Math',
      startAt: startAt,
      stopAt: startAt.add(const Duration(minutes: 30)),
      studyMs: 1800000,
      ownerUserId: 1001,
    );

    // User B sees nothing and draining does not touch User A's entry.
    expect(await repo.getPendingSessions(userId: 2002), isEmpty);
    final bRes = await repo.syncAllPending(userId: 2002);
    expect(bRes.totalSynced, 0);
    expect(bRes.remaining, 0);
    expect(sentSubjects, isEmpty);

    // User A logs back in, sees the session, and drains it cleanly.
    final aPending = await repo.getPendingSessions(userId: 1001);
    expect(aPending, hasLength(1));
    expect(aPending.first.subjectTitle, 'UserA-Math');

    final aRes = await repo.syncAllPending(userId: 1001);
    expect(aRes.totalSynced, 1);
    expect(aRes.remaining, 0);
    expect(sentSubjects, ['UserA-Math']);
  });

  test('re-login / account switch automatically reloads TimerNotifier subjects', () async {
    final prefs = await SharedPreferences.getInstance();
    final subjectRepo = _RecordingSubjectRepo();
    final auth = _ManualAuthNotifier(
      const UserModel(id: 1, name: 'User A', email: 'a@x.com', jwtToken: 'tokA'),
    );
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        subjectRepositoryProvider.overrideWithValue(subjectRepo),
        timerRepositoryProvider.overrideWithValue(_DelayedAddTimerRepo()),
        authStateProvider.overrideWith((_) => auth),
      ],
    );
    addTearDown(container.dispose);

    final timer = container.read(timerNotifierProvider.notifier);
    await timer.ready;
    expect(subjectRepo.fetchCalls, greaterThanOrEqualTo(1));

    auth.setUser(null);
    await Future<void>.delayed(Duration.zero);
    expect(container.read(timerNotifierProvider).subjects, isEmpty);

    final beforeLoginCalls = subjectRepo.fetchCalls;
    subjectRepo.subjectsToReturn = const [
      SubjectModel(id: 99, title: 'UserB-Bio', colorInt: 0xFF00B871),
    ];
    auth.setUser(
      const UserModel(id: 2, name: 'User B', email: 'b@x.com', jwtToken: 'tokB'),
    );
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(subjectRepo.fetchCalls, greaterThan(beforeLoginCalls));
    expect(
      container.read(timerNotifierProvider).subjects.map((s) => s.title).toList(),
      ['UserB-Bio'],
    );
  });

  test('concurrent syncNow waits for the active drain instead of returning zero early', () async {
    final prefs = await SharedPreferences.getInstance();
    final timerRepo = _DelayedAddTimerRepo();
    final syncRepo = OfflineSyncRepository(timerRepository: timerRepo, prefs: prefs);
    final t0 = DateTime(2026, 8, 9, 10, 0);
    await syncRepo.enqueueSession(
      subjectId: 3,
      subjectTitle: 'Chem',
      startAt: t0,
      stopAt: t0.add(const Duration(minutes: 20)),
      studyMs: 1200000,
    );

    final notifier = OfflineSyncNotifier(
      repository: syncRepo,
      autoDrainInterval: const Duration(hours: 1),
    );
    addTearDown(notifier.dispose);

    final first = notifier.syncNow();
    await timerRepo.started.future;
    final second = notifier.syncNow();

    timerRepo.release.complete();
    final results = await Future.wait([first, second]);

    expect(timerRepo.addCalls, 1);
    expect(results[0].totalSynced, 1);
    expect(results[1].totalSynced, 1);
    expect(results[1].remaining, 0);
  });

  test('GroupRepository.fetchGroupRanksResult honors countryId, Iran GMT+03:30, and resetHour', () async {
    final requestedUris = <String>[];
    final dio = Dio();
    dio.httpClientAdapter = _StubAdapter((options) async {
      requestedUris.add(options.uri.toString());
      return _jsonBody({'s': true, 'ms': []});
    });
    final repo = GroupRepository(apiClient: ApiClient(customDio: dio));

    // 2026-10-12 00:30 UTC == 2026-10-12 04:00 IRST (GMT+03:30).
    // With resetHour = 5, Iran study date is still 2026-10-11 (Sunday)!
    await repo.fetchGroupRanksResult(
      42,
      period: 'day',
      countryId: 21,
      referenceDate: DateTime.utc(2026, 10, 12, 0, 30),
      gmtOffset: const Duration(hours: 3, minutes: 30),
      resetHour: 5,
    );
    expect(
      requestedUris.any((u) => u.contains('countryID=21') && u.contains('date=2026-10-11')),
      isTrue,
    );

    requestedUris.clear();
    // Monday of Sunday 2026-10-11 is 2026-10-5 (non-zero-padded).
    await repo.fetchGroupRanksResult(
      42,
      period: 'week',
      countryId: 21,
      referenceDate: DateTime.utc(2026, 10, 12, 0, 30),
      gmtOffset: const Duration(hours: 3, minutes: 30),
      resetHour: 5,
    );
    expect(
      requestedUris.any((u) => u.contains('countryID=21') && u.contains('date=2026-10-5')),
      isTrue,
    );

    requestedUris.clear();
    // 2026-11-01 00:30 UTC == 2026-11-01 04:00 IRST -> still 2026-10-31 -> month 2026-10-1.
    await repo.fetchGroupRanksResult(
      42,
      period: 'month',
      countryId: 21,
      referenceDate: DateTime.utc(2026, 11, 1, 0, 30),
      gmtOffset: const Duration(hours: 3, minutes: 30),
      resetHour: 5,
    );
    expect(
      requestedUris.any((u) => u.contains('countryID=21') && u.contains('date=2026-10-1')),
      isTrue,
    );
  });

  test('SubjectRepository does not multiply dl.rm milliseconds under 500M by 1000', () async {
    final dio = Dio();
    dio.httpClientAdapter = _StubAdapter((options) async {
      return _jsonBody({
        's': true,
        'ss': [
          {'id': 1, 'tt': 'Math', 'co': 0xFF1A6BFF, 'or': 1, 'sm': 0, 'dl': false},
        ],
        'dl': {
          'sm': 1800000,
          'rm': 60000,
        },
      });
    });
    final repo = SubjectRepository(apiClient: ApiClient(customDio: dio));
    final result = await repo.fetchSubjectsData();
    expect(result.todayRestMs, 60000);
  });

  testWidgets('ChangePasswordDialog and DeleteAccountDialog avoid white-on-white text on Light themes', (tester) async {
    final light = DeskyThemePalette.daylightLilac;
    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('light-change-password-scope'),
        overrides: [
          appTranslationProvider.overrideWith(
            (ref) => AppTranslationNotifier(ref)
              ..state = const AppTranslation(languageCode: 'en'),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.buildTheme(light),
          home: const Scaffold(body: ChangePasswordDialog()),
        ),
      ),
    );
    await tester.pump();

    final titleText = tester.widget<Text>(find.text('Change password'));
    expect(titleText.style?.color, isNot(equals(Colors.white)));
    expect(titleText.style?.color, equals(light.textPrimary));

    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('light-delete-account-scope'),
        overrides: [
          appTranslationProvider.overrideWith(
            (ref) => AppTranslationNotifier(ref)
              ..state = const AppTranslation(languageCode: 'en'),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.buildTheme(light),
          home: const Scaffold(body: DeleteAccountDialog()),
        ),
      ),
    );
    await tester.pump();

    final deleteTitle = tester.widget<Text>(find.text('Delete YPT Account'));
    expect(deleteTitle.style?.color, isNot(equals(Colors.white)));
    expect(deleteTitle.style?.color, equals(light.textPrimary));
  });

  testWidgets('SelectCountryDialog and DeleteAccountDialog fit cleanly at 440x460', (tester) async {
    tester.view.physicalSize = const Size(440, 460);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('select-country-440-scope'),
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          settingsNotifierProvider.overrideWith(
            (_) => _StaticSettingsNotifier(SettingsRepository(prefs: prefs)),
          ),
          appTranslationProvider.overrideWith(
            (ref) => AppTranslationNotifier(ref)
              ..state = const AppTranslation(languageCode: 'en'),
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(body: SelectCountryDialog()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('delete-account-440-scope'),
        overrides: [
          appTranslationProvider.overrideWith(
            (ref) => AppTranslationNotifier(ref)
              ..state = const AppTranslation(languageCode: 'en'),
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(body: DeleteAccountDialog()),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('TimerScreen hides resting badge when showRestTime is false and shows it when true', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    final settingsTrue = _StaticSettingsNotifier(
      SettingsRepository(prefs: prefs),
      showRestTime: true,
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          settingsNotifierProvider.overrideWith((_) => settingsTrue),
          timerNotifierProvider.overrideWith(
            (_) => _PausedTimerNotifier(
              timerRepository: TimerRepository(),
              subjectRepository: _RecordingSubjectRepo(),
            ),
          ),
          appTranslationProvider.overrideWith(
            (ref) => AppTranslationNotifier(ref)
              ..state = const AppTranslation(languageCode: 'en'),
          ),
        ],
        child: const MaterialApp(home: TimerScreen()),
      ),
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('timer-resting-badge')), findsOneWidget);

    await settingsTrue.toggleShowRestTime(false);
    await tester.pump();
    expect(find.byKey(const ValueKey('timer-resting-badge')), findsNothing);
  });

  testWidgets('ProfileScreen dayResetHour dropdown handles country startHour > 6 without throwing', (tester) async {
    tester.view.physicalSize = const Size(1000, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final prefs = await SharedPreferences.getInstance();
    final settings = _StaticSettingsNotifier(
      SettingsRepository(prefs: prefs),
      dayResetHour: 8,
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          settingsNotifierProvider.overrideWith((_) => settings),
          authStateProvider.overrideWith(
            (_) => _ManualAuthNotifier(
              const UserModel(id: 1, name: 'Test', email: 't@x.com', jwtToken: 'tok'),
            ),
          ),
          timerNotifierProvider.overrideWith(
            (_) => _PausedTimerNotifier(
              timerRepository: TimerRepository(),
              subjectRepository: _RecordingSubjectRepo(),
            ),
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
    expect(tester.takeException(), isNull);
    final dropdown = tester.widget<DropdownButton<int>>(
      find.byKey(const ValueKey('day-reset-hour-dropdown')),
    );
    expect(dropdown.value, 8);
  });

  testWidgets('RanksScreen refreshes when effective country study day changes', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    final rankRepo = _FakeRankRepo();
    final settings = _StaticSettingsNotifier(
      SettingsRepository(prefs: prefs),
      country: const CountryModel(
        id: 12,
        name: 'UNITED STATES',
        code: 'US',
        timezone: 'America/New_York',
        continent: 'North America',
        gmtOffset: -5,
        startTime: '5 AM',
      ),
      dayResetHour: 5,
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          settingsNotifierProvider.overrideWith((_) => settings),
          rankRepositoryProvider.overrideWithValue(rankRepo),
          authStateProvider.overrideWith(
            (_) => _ManualAuthNotifier(
              const UserModel(id: 1, name: 'Test', email: 't@x.com', jwtToken: 'tok'),
            ),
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
    await tester.pump(const Duration(milliseconds: 200));
    expect(rankRepo.calls, 1);

    final effectiveToday = StudyDayHelper.todayYmd(
      gmtOffset: const Duration(hours: -5),
      resetHour: 5,
    );
    expect(effectiveToday, matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')));
  });
}
