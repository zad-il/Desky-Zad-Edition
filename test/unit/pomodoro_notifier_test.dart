import 'package:desky/core/localization/app_translation.dart';
import 'package:desky/core/services/windows_alert_service.dart';
import 'package:desky/data/models/subject_model.dart';
import 'package:desky/data/models/user_model.dart';
import 'package:desky/data/repositories/auth_repository.dart';
import 'package:desky/data/repositories/settings_repository.dart';
import 'package:desky/data/repositories/subject_repository.dart';
import 'package:desky/data/repositories/timer_repository.dart';
import 'package:desky/features/auth/auth_notifier.dart';
import 'package:desky/features/pomodoro/pomodoro_models.dart';
import 'package:desky/features/pomodoro/pomodoro_notifier.dart';
import 'package:desky/features/profile/profile_screen.dart';
import 'package:desky/features/settings/settings_notifier.dart';
import 'package:desky/features/settings/widgets/alarm_sound_dialog.dart';
import 'package:desky/features/timer/timer_notifier.dart';
import 'package:desky/features/timer/timer_session_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _StubTimerRepository extends TimerRepository {
  @override
  Future<bool> startStudy({
    required String subjectTitle,
    required int subjectId,
    required DateTime startAt,
    int? taskId,
  }) async =>
      true;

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

class _StubSubjectRepository extends SubjectRepository {
  @override
  Future<SubjectFetchResult> fetchSubjectsData({
    String language = 'en',
    String timezone = 'UTC',
    int version = 810041,
    Duration? gmtOffset,
  }) async =>
      const SubjectFetchResult(
        subjects: [SubjectModel(id: 1, title: 'Math', colorInt: 0xFF1A6BFF)],
        todayTotalMs: 0,
      );
}

class _NoopTimerNotifier extends TimerNotifier {
  _NoopTimerNotifier()
      : super(
          timerRepository: TimerRepository(),
          subjectRepository: SubjectRepository(),
        );

  @override
  Future<void> loadSubjects() async {}

  @override
  Future<void> reconcileWithServer() async {}
}

class _FakeAlertService extends WindowsAlertService {
  int playCalls = 0;
  int stopCalls = 0;
  int flashCalls = 0;
  int stopFlashCalls = 0;
  String? lastSound;
  int? lastRepeat;
  VoidCallback? lastOnFinished;

  List<AlarmSoundOption> sounds = const [
    AlarmSoundOption(
      id: r'C:\Windows\Media\Alarm01.wav',
      label: 'Alarm 01',
      path: r'C:\Windows\Media\Alarm01.wav',
    ),
    AlarmSoundOption(
      id: r'C:\Windows\Media\chimes.wav',
      label: 'Chimes',
      path: r'C:\Windows\Media\chimes.wav',
    ),
  ];

  @override
  Future<List<AlarmSoundOption>> listAvailableSounds() async => sounds;

  @override
  Future<void> playAlarm({
    required String soundSetting,
    required int repeatCount,
    VoidCallback? onFinished,
  }) async {
    playCalls++;
    lastSound = soundSetting;
    lastRepeat = repeatCount;
    lastOnFinished = onFinished;
  }

  @override
  Future<void> stopAlarm() async {
    stopCalls++;
  }

  @override
  Future<void> flashTaskbar() async {
    flashCalls++;
  }

  @override
  Future<void> stopFlash() async {
    stopFlashCalls++;
  }
}

class _Harness {
  DateTime clock = DateTime(2026, 12, 31, 10, 0, 0);
  bool hasSubject = true;
  bool isRunning = false;
  bool isPaused = false;
  bool refuseStart = false;
  int startCalls = 0;
  int pauseCalls = 0;
  int stopCalls = 0;
  String soundSetting = r'C:\Windows\Media\Alarm02.wav';
  int repeatCount = 4;

  final _FakeAlertService alerts = _FakeAlertService();
  late final PomodoroNotifier notifier;

  _Harness(SharedPreferences prefs) {
    notifier = PomodoroNotifier(
      startStudy: () async {
        startCalls++;
        if (refuseStart) {
          isRunning = false;
          return;
        }
        isRunning = true;
        isPaused = false;
      },
      pauseStudy: () async {
        pauseCalls++;
        isRunning = false;
        isPaused = true;
      },
      stopStudy: () async {
        stopCalls++;
        isRunning = false;
        isPaused = false;
      },
      hasSubject: () => hasSubject,
      isTimerRunning: () => isRunning,
      isTimerPaused: () => isPaused,
      alertService: alerts,
      soundSettingReader: () => soundSetting,
      repeatCountReader: () => repeatCount,
      prefs: prefs,
      now: () => clock,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('PomodoroConfig clamps values and persists round-trip in SharedPreferences', () async {
    final prefs = await SharedPreferences.getInstance();
    final h = _Harness(prefs);
    addTearDown(h.notifier.dispose);

    await h.notifier.updateConfig(
      const PomodoroConfig(
        enabled: true,
        focusMinutes: 999,
        shortBreakMinutes: 0,
        longBreakMinutes: 0, // disables long break
        cyclesBeforeLongBreak: 50,
        autoStartBreak: false,
        autoStartFocus: true,
      ),
    );

    expect(h.notifier.state.config.focusMinutes, 180);
    expect(h.notifier.state.config.shortBreakMinutes, 1);
    expect(h.notifier.state.config.longBreakMinutes, 0);
    expect(h.notifier.state.config.cyclesBeforeLongBreak, 12);

    final reloaded = PomodoroConfig.tryParse(
      prefs.getString(PomodoroConfig.storageKey),
    );
    expect(reloaded, isNotNull);
    expect(reloaded!.enabled, isTrue);
    expect(reloaded.longBreakMinutes, 0);
    expect(reloaded.autoStartBreak, isFalse);
    expect(reloaded.autoStartFocus, isTrue);
  });

  test('Focus completion calls pauseStudy, plays configured alarm + flashes taskbar, and auto-starts break', () async {
    final prefs = await SharedPreferences.getInstance();
    final h = _Harness(prefs);
    addTearDown(h.notifier.dispose);

    await h.notifier.updateConfig(
      const PomodoroConfig(
        enabled: true,
        focusMinutes: 25,
        shortBreakMinutes: 5,
        longBreakMinutes: 15,
        cyclesBeforeLongBreak: 2,
        autoStartBreak: true,
        autoStartFocus: false,
      ),
    );

    final started = await h.notifier.startFocus();
    expect(started, isTrue);
    expect(h.startCalls, 1);
    expect(h.notifier.state.phase, PomodoroPhase.focus);

    // Advance past 25 minutes.
    h.clock = h.clock.add(const Duration(minutes: 25));
    await h.notifier.syncClock();

    expect(h.pauseCalls, 1);
    expect(h.alerts.playCalls, 1);
    expect(h.alerts.lastSound, r'C:\Windows\Media\Alarm02.wav');
    expect(h.alerts.lastRepeat, 4);
    expect(h.alerts.flashCalls, 1);
    expect(h.notifier.state.phase, PomodoroPhase.shortBreak);
    expect(h.notifier.state.completedFocusCount, 1);
    expect(h.notifier.state.awaitingNextPhase, isFalse);
    expect(h.notifier.state.isAlarmRinging, isTrue);
  });

  test('Final cycle with longBreakMinutes == 0 triggers alarm, stops timer, and resets to idle without looping', () async {
    final prefs = await SharedPreferences.getInstance();
    final h = _Harness(prefs);
    addTearDown(h.notifier.dispose);

    await h.notifier.updateConfig(
      const PomodoroConfig(
        enabled: true,
        focusMinutes: 10,
        shortBreakMinutes: 2,
        longBreakMinutes: 0,
        cyclesBeforeLongBreak: 2,
        autoStartBreak: true,
        autoStartFocus: true,
      ),
    );

    await h.notifier.startFocus();
    // Cycle 1 Focus -> Short Break
    h.clock = h.clock.add(const Duration(minutes: 10));
    await h.notifier.syncClock();
    expect(h.notifier.state.phase, PomodoroPhase.shortBreak);
    expect(h.notifier.state.currentCycle, 1);

    // Short Break -> Cycle 2 Focus
    h.clock = h.clock.add(const Duration(minutes: 2));
    await h.notifier.syncClock();
    expect(h.notifier.state.phase, PomodoroPhase.focus);
    expect(h.notifier.state.currentCycle, 2);
    expect(h.startCalls, 2);

    final playsBefore = h.alerts.playCalls;
    final flashesBefore = h.alerts.flashCalls;

    // Final Cycle 2 Focus finishes with longBreakMinutes == 0 -> stops completely
    h.clock = h.clock.add(const Duration(minutes: 10));
    await h.notifier.syncClock();

    expect(h.alerts.playCalls, playsBefore + 1);
    expect(h.alerts.flashCalls, flashesBefore + 1);
    expect(h.stopCalls, 1);
    expect(h.startCalls, 2);
    expect(h.notifier.state.phase, PomodoroPhase.idle);
    expect(h.notifier.state.currentCycle, 1);
    expect(h.notifier.state.awaitingNextPhase, isFalse);
    expect(h.notifier.state.isPaused, isFalse);
    expect(h.notifier.state.isAlarmRinging, isTrue);
    expect(h.notifier.state.remainingMs, 10 * 60000);
    expect(h.notifier.state.phaseTotalMs, 10 * 60000);
  });

  test('Final cycle with longBreakMinutes > 0 completes after Long Break without looping even with autoStartFocus=true', () async {
    final prefs = await SharedPreferences.getInstance();
    final h = _Harness(prefs);
    addTearDown(h.notifier.dispose);

    await h.notifier.updateConfig(
      const PomodoroConfig(
        enabled: true,
        focusMinutes: 10,
        shortBreakMinutes: 2,
        longBreakMinutes: 8,
        cyclesBeforeLongBreak: 2,
        autoStartBreak: true,
        autoStartFocus: true,
      ),
    );

    await h.notifier.startFocus();
    // Cycle 1 Focus -> Short Break
    h.clock = h.clock.add(const Duration(minutes: 10));
    await h.notifier.syncClock();
    expect(h.notifier.state.phase, PomodoroPhase.shortBreak);

    // Short Break -> Cycle 2 Focus
    h.clock = h.clock.add(const Duration(minutes: 2));
    await h.notifier.syncClock();
    expect(h.notifier.state.phase, PomodoroPhase.focus);
    expect(h.notifier.state.currentCycle, 2);

    // Cycle 2 Focus -> Long Break
    h.clock = h.clock.add(const Duration(minutes: 10));
    await h.notifier.syncClock();
    expect(h.notifier.state.phase, PomodoroPhase.longBreak);
    expect(h.pauseCalls, 2);

    final playsBefore = h.alerts.playCalls;
    final flashesBefore = h.alerts.flashCalls;

    // Long Break finishes -> stops completely, does NOT wrap to Cycle 1
    h.clock = h.clock.add(const Duration(minutes: 8));
    await h.notifier.syncClock();

    expect(h.alerts.playCalls, playsBefore + 1);
    expect(h.alerts.flashCalls, flashesBefore + 1);
    expect(h.stopCalls, 1);
    expect(h.startCalls, 2);
    expect(h.notifier.state.phase, PomodoroPhase.idle);
    expect(h.notifier.state.currentCycle, 1);
    expect(h.notifier.state.awaitingNextPhase, isFalse);
    expect(h.notifier.state.isPaused, isFalse);
    expect(h.notifier.state.isAlarmRinging, isTrue);
    expect(h.notifier.state.remainingMs, 10 * 60000);
    expect(h.notifier.state.phaseTotalMs, 10 * 60000);
  });

  test('skipBreak during longBreak stops alerts, calls stopStudy, and resets to idle', () async {
    final prefs = await SharedPreferences.getInstance();
    final h = _Harness(prefs);
    addTearDown(h.notifier.dispose);

    await h.notifier.updateConfig(
      const PomodoroConfig(
        enabled: true,
        focusMinutes: 10,
        shortBreakMinutes: 2,
        longBreakMinutes: 8,
        cyclesBeforeLongBreak: 1,
        autoStartBreak: true,
        autoStartFocus: true,
      ),
    );

    await h.notifier.startFocus();
    h.clock = h.clock.add(const Duration(minutes: 10));
    await h.notifier.syncClock();
    expect(h.notifier.state.phase, PomodoroPhase.longBreak);

    final stopAlertCallsBefore = h.alerts.stopCalls;
    final stopFlashCallsBefore = h.alerts.stopFlashCalls;
    await h.notifier.skipBreak();

    expect(h.alerts.stopCalls, stopAlertCallsBefore + 1);
    expect(h.alerts.stopFlashCalls, stopFlashCallsBefore + 1);
    expect(h.stopCalls, 1);
    expect(h.startCalls, 1);
    expect(h.notifier.state.phase, PomodoroPhase.idle);
    expect(h.notifier.state.currentCycle, 1);
    expect(h.notifier.state.isAlarmRinging, isFalse);
  });

  testWidgets('PomodoroNotifier.setBackgrounded swaps to one-shot expiry timer and resumes 1s ticks on restore', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    final h = _Harness(prefs);

    await h.notifier.updateConfig(
      const PomodoroConfig(
        enabled: true,
        focusMinutes: 1,
        shortBreakMinutes: 5,
        longBreakMinutes: 0,
        cyclesBeforeLongBreak: 2,
        autoStartBreak: true,
        autoStartFocus: false,
      ),
    );

    await h.notifier.startFocus();
    var emissions = 0;
    h.notifier.addListener((_) => emissions++, fireImmediately: false);

    // Minimizing cancels the 1s ticker: zero state emissions before expiry.
    h.notifier.setBackgrounded(true);
    h.clock = h.clock.add(const Duration(seconds: 59));
    await tester.pump(const Duration(seconds: 59));
    expect(emissions, 0);
    expect(h.notifier.state.phase, PomodoroPhase.focus);

    // One-shot expiry timer fires at phaseEndsAt + 50ms.
    h.clock = h.clock.add(const Duration(milliseconds: 1050));
    await tester.pump(const Duration(milliseconds: 1050));
    expect(h.notifier.state.phase, PomodoroPhase.shortBreak);
    expect(h.pauseCalls, 1);
    expect(h.alerts.playCalls, 1);

    // While still minimized during auto-started break, no 1s ticks run.
    emissions = 0;
    h.clock = h.clock.add(const Duration(seconds: 10));
    await tester.pump(const Duration(seconds: 10));
    expect(emissions, 0);

    // Restoring snaps remainingMs immediately and restarts 1s ticking.
    h.notifier.setBackgrounded(false);
    expect(h.notifier.state.remainingMs, (5 * 60 - 10) * 1000);
    final emissionsOnRestore = emissions;
    h.clock = h.clock.add(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 2));
    expect(emissions, greaterThan(emissionsOnRestore));

    h.notifier.dispose();
  });

  testWidgets('TimerNotifier.setBackgrounded cancels 1s ticks and snaps to wall clock on restore', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    final notifier = TimerNotifier(
      timerRepository: _StubTimerRepository(),
      subjectRepository: _StubSubjectRepository(),
      sessionStore: TimerSessionStore(prefs: prefs),
    );
    await notifier.ready;
    await notifier.loadSubjects();
    await notifier.startStudy();

    var emissions = 0;
    notifier.addListener((_) => emissions++, fireImmediately: false);

    notifier.setBackgrounded(true);
    await tester.pump(const Duration(seconds: 15));
    expect(emissions, 0);

    // Simulate 3 minutes elapsed while minimized, then restore.
    notifier.state = notifier.state.copyWith(
      sessionStartAt: DateTime.now().subtract(const Duration(minutes: 3)),
    );
    notifier.setBackgrounded(false);
    expect(notifier.state.sessionElapsedMs, greaterThanOrEqualTo(179000));

    final afterRestoreEmissions = emissions;
    await tester.pump(const Duration(seconds: 2));
    expect(emissions, greaterThan(afterRestoreEmissions));

    notifier.dispose();
  });

  test('Break completion respects autoStartFocus=false vs true', () async {
    final prefs = await SharedPreferences.getInstance();
    final h = _Harness(prefs);
    addTearDown(h.notifier.dispose);

    await h.notifier.updateConfig(
      const PomodoroConfig(
        enabled: true,
        focusMinutes: 10,
        shortBreakMinutes: 5,
        autoStartBreak: true,
        autoStartFocus: false,
      ),
    );

    await h.notifier.startFocus();
    expect(h.startCalls, 1);

    h.clock = h.clock.add(const Duration(minutes: 10));
    await h.notifier.syncClock();
    expect(h.notifier.state.phase, PomodoroPhase.shortBreak);

    h.clock = h.clock.add(const Duration(minutes: 5));
    await h.notifier.syncClock();
    expect(h.notifier.state.phase, PomodoroPhase.focus);
    expect(h.notifier.state.awaitingNextPhase, isTrue);
    expect(h.startCalls, 1); // Did NOT auto-call startStudy

    await h.notifier.resume();
    expect(h.startCalls, 2);
    expect(h.notifier.state.awaitingNextPhase, isFalse);
  });

  test('Wall-clock 3-hour sleep jump advances at most ONE phase and triggers ONE alarm', () async {
    final prefs = await SharedPreferences.getInstance();
    final h = _Harness(prefs);
    addTearDown(h.notifier.dispose);

    await h.notifier.updateConfig(
      const PomodoroConfig(
        enabled: true,
        focusMinutes: 25,
        shortBreakMinutes: 5,
        autoStartBreak: true,
        autoStartFocus: true,
      ),
    );

    await h.notifier.startFocus();
    h.clock = h.clock.add(const Duration(hours: 3));
    await h.notifier.syncClock();

    expect(h.notifier.state.phase, PomodoroPhase.shortBreak);
    expect(h.alerts.playCalls, 1);
    expect(h.alerts.flashCalls, 1);
  });

  test('Manual pause/resume/stop, remote stop, server refusal, and logout sync cleanly', () async {
    final prefs = await SharedPreferences.getInstance();
    final h = _Harness(prefs);
    addTearDown(h.notifier.dispose);

    // Server refusal (_rollbackStart)
    h.refuseStart = true;
    final refused = await h.notifier.startFocus();
    expect(refused, isFalse);
    expect(h.notifier.state.phase, PomodoroPhase.idle);
    h.refuseStart = false;

    // Manual pause & resume
    await h.notifier.startFocus();
    h.clock = h.clock.add(const Duration(minutes: 5));
    h.notifier.handleTimerStatusChanged(
      prevRunning: true,
      prevPaused: false,
      nextRunning: false,
      nextPaused: true,
    );
    expect(h.notifier.state.isPaused, isTrue);
    expect(h.notifier.state.remainingMs, 20 * 60000);

    h.notifier.handleTimerStatusChanged(
      prevRunning: false,
      prevPaused: true,
      nextRunning: true,
      nextPaused: false,
    );
    expect(h.notifier.state.isPaused, isFalse);

    // Remote stop from YPT mobile (no alarm)
    final alarmsBefore = h.alerts.playCalls;
    h.notifier.handleTimerStatusChanged(
      prevRunning: true,
      prevPaused: false,
      nextRunning: false,
      nextPaused: false,
    );
    expect(h.notifier.state.phase, PomodoroPhase.idle);
    expect(h.alerts.playCalls, alarmsBefore);

    // Logout stops alarm/flash and resets
    await h.notifier.startFocus();
    await h.notifier.resetOnAccountChange();
    expect(h.notifier.state.phase, PomodoroPhase.idle);
    expect(h.alerts.stopCalls, greaterThan(0));
    expect(h.alerts.stopFlashCalls, greaterThan(0));
  });

  test('SettingsNotifier persists alarmSound and alarmRepeatCount', () async {
    final prefs = await SharedPreferences.getInstance();
    final repo = SettingsRepository(prefs: prefs);
    final notifier = SettingsNotifier(repo);
    addTearDown(notifier.dispose);

    await notifier.setAlarmSound(r'C:\Windows\Media\chimes.wav');
    await notifier.setAlarmRepeatCount(5);

    expect(notifier.state.alarmSound, r'C:\Windows\Media\chimes.wav');
    expect(notifier.state.alarmRepeatCount, 5);
    expect(repo.getInitialAlarmSound(), r'C:\Windows\Media\chimes.wav');
    expect(repo.getInitialAlarmRepeatCount(), 5);
  });

  testWidgets('ProfileScreen keeps exact dropdown/switch counts and opens AlarmSoundDialog at 440x460', (tester) async {
    tester.view.physicalSize = const Size(440, 460);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final prefs = await SharedPreferences.getInstance();
    final fakeAlerts = _FakeAlertService();
    const mockUser = UserModel(
      id: 1,
      name: 'User',
      email: 'u@example.com',
      jwtToken: 'tok',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          windowsAlertServiceProvider.overrideWithValue(fakeAlerts),
          appTranslationProvider.overrideWith(
            (ref) => AppTranslationNotifier(ref)
              ..state = const AppTranslation(languageCode: 'en'),
          ),
          authStateProvider.overrideWith(
            (ref) => AuthNotifier(AuthRepository())
              ..state = const AuthState(user: mockUser),
          ),
          settingsNotifierProvider.overrideWith(
            (ref) => SettingsNotifier(SettingsRepository(prefs: prefs)),
          ),
          timerNotifierProvider.overrideWith((_) => _NoopTimerNotifier()),
        ],
        child: MaterialApp(
          theme: ThemeData(splashFactory: InkRipple.splashFactory),
          home: const ProfileScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(DropdownButton<String>), findsOneWidget);
    expect(find.byType(DropdownButton<int>), findsOneWidget);
    expect(find.byType(SwitchListTile), findsOneWidget);
    expect(find.text('Pomodoro Alarm Sound'), findsNothing);

    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          windowsAlertServiceProvider.overrideWithValue(fakeAlerts),
          settingsNotifierProvider.overrideWith(
            (ref) => SettingsNotifier(SettingsRepository(prefs: prefs)),
          ),
        ],
        child: MaterialApp(
          theme: ThemeData(splashFactory: InkRipple.splashFactory),
          home: const Scaffold(body: AlarmSoundDialog()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(AlarmSoundDialog), findsOneWidget);
    expect(tester.takeException(), isNull);
    expect(find.text('5×'), findsOneWidget);
    expect(find.text('Alarm 01'), findsOneWidget);
  });
}
