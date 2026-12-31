import 'package:desky/core/localization/app_translation.dart';
import 'package:desky/core/services/windows_alert_service.dart';
import 'package:desky/core/theme/app_colors.dart';
import 'package:desky/core/theme/app_theme.dart';
import 'package:desky/data/models/subject_model.dart';
import 'package:desky/data/repositories/offline_sync_repository.dart';
import 'package:desky/data/repositories/settings_repository.dart';
import 'package:desky/data/repositories/subject_repository.dart';
import 'package:desky/data/repositories/timer_repository.dart';
import 'package:desky/features/pomodoro/pomodoro_models.dart';
import 'package:desky/features/pomodoro/pomodoro_notifier.dart';
import 'package:desky/features/pomodoro/widgets/pomodoro_config_dialog.dart';
import 'package:desky/features/settings/settings_notifier.dart';
import 'package:desky/features/timer/offline_sync_notifier.dart';
import 'package:desky/features/timer/timer_notifier.dart';
import 'package:desky/features/timer/timer_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeTimerRepository extends TimerRepository {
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
  }) async =>
      const StudySubmitResult.success({'s': true, 'dl': {'sm': 0}});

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

class _FakeSubjectRepository extends SubjectRepository {
  @override
  Future<SubjectFetchResult> fetchSubjectsData({
    String language = 'en',
    String timezone = 'UTC',
    int version = 810041,
    Duration? gmtOffset,
  }) async =>
      const SubjectFetchResult(
        subjects: [
          SubjectModel(id: 1, title: 'Math', colorInt: 0xFF1A6BFF),
        ],
        todayTotalMs: 0,
      );
}

class _FakeAlertService extends WindowsAlertService {
  int stopCalls = 0;
  int stopFlashCalls = 0;

  @override
  Future<List<AlarmSoundOption>> listAvailableSounds() async => const [
        AlarmSoundOption(
          id: r'C:\Windows\Media\Alarm01.wav',
          label: 'Alarm 01',
          path: r'C:\Windows\Media\Alarm01.wav',
        ),
      ];

  @override
  Future<void> playAlarm({
    required String soundSetting,
    required int repeatCount,
    VoidCallback? onFinished,
  }) async {}

  @override
  Future<void> stopAlarm() async {
    stopCalls++;
  }

  @override
  Future<void> flashTaskbar() async {}

  @override
  Future<void> stopFlash() async {
    stopFlashCalls++;
  }
}

class _ManualPomodoroNotifier extends PomodoroNotifier {
  _ManualPomodoroNotifier({
    required super.alertService,
    required super.prefs,
  }) : super(
          startStudy: () async {},
          pauseStudy: () async {},
          stopStudy: () async {},
          hasSubject: () => true,
          isTimerRunning: () => false,
          isTimerPaused: () => false,
          soundSettingReader: () => 'default',
          repeatCountReader: () => 3,
        );

  void setTestState(PomodoroState next) {
    state = next;
  }
}

Widget _wrapApp({
  required SharedPreferences prefs,
  required _FakeAlertService alerts,
  required DeskyThemePalette palette,
  required Widget home,
  PomodoroNotifier? pomodoroOverride,
}) {
  final timerRepo = _FakeTimerRepository();
  final subjectRepo = _FakeSubjectRepository();
  final offlineRepo = OfflineSyncRepository(
    timerRepository: timerRepo,
    prefs: prefs,
  );
  return ProviderScope(
    key: UniqueKey(),
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      windowsAlertServiceProvider.overrideWithValue(alerts),
      timerRepositoryProvider.overrideWithValue(timerRepo),
      subjectRepositoryProvider.overrideWithValue(subjectRepo),
      offlineSyncRepositoryProvider.overrideWithValue(offlineRepo),
      settingsNotifierProvider.overrideWith(
        (_) => SettingsNotifier(SettingsRepository(prefs: prefs)),
      ),
      appTranslationProvider.overrideWith(
        (ref) => AppTranslationNotifier(ref)
          ..state = const AppTranslation(languageCode: 'en'),
      ),
      if (pomodoroOverride != null)
        pomodoroNotifierProvider.overrideWith((_) => pomodoroOverride),
    ],
    child: MaterialApp(
      theme: AppTheme.buildTheme(palette),
      home: home,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('switching between Stopwatch and Pomodoro toggles mode, persists, and keeps single ElevatedButton when idle', (tester) async {
    tester.view.physicalSize = const Size(820, 560);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final prefs = await SharedPreferences.getInstance();
    final alerts = _FakeAlertService();

    await tester.pumpWidget(
      _wrapApp(
        prefs: prefs,
        alerts: alerts,
        palette: DeskyThemePalette.amoledLilac,
        home: const TimerScreen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ElevatedButton), findsOneWidget);
    expect(find.byKey(const ValueKey('pomodoro-schedule-chip')), findsNothing);

    await tester.tap(find.text('Pomodoro'));
    await tester.pumpAndSettle();

    final header = find.byKey(TimerScreen.headerKey);
    expect(
      find.descendant(
        of: header,
        matching: find.byKey(const ValueKey('pomodoro-schedule-chip')),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: header, matching: find.text('Stopwatch')),
      findsOneWidget,
    );
    expect(find.text('25/5 · 4×'), findsOneWidget);
    expect(find.text('00:25:00'), findsOneWidget);
    expect(find.byType(ElevatedButton), findsOneWidget);

    final saved = PomodoroConfig.tryParse(
      prefs.getString(PomodoroConfig.storageKey),
    );
    expect(saved?.enabled, isTrue);

    await tester.tap(find.text('Stopwatch'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('pomodoro-schedule-chip')), findsNothing);
    expect(find.byType(ElevatedButton), findsOneWidget);
  });

  testWidgets('PomodoroConfigDialog updates schedule to 30/5 · 4× and persists in SharedPreferences', (tester) async {
    tester.view.physicalSize = const Size(820, 560);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final prefs = await SharedPreferences.getInstance();
    final alerts = _FakeAlertService();

    await tester.pumpWidget(
      _wrapApp(
        prefs: prefs,
        alerts: alerts,
        palette: DeskyThemePalette.amoledLilac,
        home: const TimerScreen(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Pomodoro'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('pomodoro-schedule-chip')));
    await tester.pumpAndSettle();

    expect(find.byType(PomodoroConfigDialog), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('pomo-focus-field')), '30');
    await tester.enterText(find.byKey(const ValueKey('pomo-short-field')), '5');
    await tester.enterText(find.byKey(const ValueKey('pomo-cycles-field')), '4');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Save'));
    await tester.pumpAndSettle();

    expect(find.text('30/5 · 4×'), findsOneWidget);
    expect(find.text('00:30:00'), findsOneWidget);

    final saved = PomodoroConfig.tryParse(
      prefs.getString(PomodoroConfig.storageKey),
    );
    expect(saved?.focusMinutes, 30);
    expect(saved?.shortBreakMinutes, 5);
    expect(saved?.cyclesBeforeLongBreak, 4);
  });

  testWidgets('PomodoroConfigDialog renders without overflow at 440x460 on Dark and Light themes', (tester) async {
    tester.view.physicalSize = const Size(440, 460);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    for (final palette in [
      DeskyThemePalette.amoledLilac,
      DeskyThemePalette.daylightLilac,
    ]) {
      final prefs = await SharedPreferences.getInstance();
      final alerts = _FakeAlertService();
      await tester.pumpWidget(
        _wrapApp(
          prefs: prefs,
          alerts: alerts,
          palette: palette,
          home: const Scaffold(body: PomodoroConfigDialog()),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'overflow for ${palette.id}');
    }
  });

  testWidgets('PomodoroConfigDialog shows presets and Focus Duration without clipping at 820x720', (tester) async {
    tester.view.physicalSize = const Size(820, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final prefs = await SharedPreferences.getInstance();
    final alerts = _FakeAlertService();
    await tester.pumpWidget(
      _wrapApp(
        prefs: prefs,
        alerts: alerts,
        palette: DeskyThemePalette.amoledLilac,
        home: const Scaffold(body: PomodoroConfigDialog()),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final presetRect = tester.getRect(find.text('25/5'));
    final focusRect = tester.getRect(find.text('Focus Duration'));
    final saveRect = tester.getRect(find.widgetWithText(ElevatedButton, 'Save'));
    expect(presetRect.top, greaterThanOrEqualTo(0));
    expect(focusRect.top, greaterThan(presetRect.bottom - 1));
    expect(saveRect.bottom, lessThanOrEqualTo(720));
    expect(find.byType(PomodoroConfigDialog), findsOneWidget);
  });

  testWidgets('TimerScreen Pomodoro states render cleanly at 440x460 on Dark and Light themes and actions update state', (tester) async {
    tester.view.physicalSize = const Size(440, 460);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    for (final palette in [
      DeskyThemePalette.amoledLilac,
      DeskyThemePalette.daylightLilac,
    ]) {
      final prefs = await SharedPreferences.getInstance();
      final alerts = _FakeAlertService();
      final manual = _ManualPomodoroNotifier(alertService: alerts, prefs: prefs);
      const cfg = PomodoroConfig(enabled: true, focusMinutes: 25, shortBreakMinutes: 5);

      await tester.pumpWidget(
        _wrapApp(
          prefs: prefs,
          alerts: alerts,
          palette: palette,
          home: const TimerScreen(),
          pomodoroOverride: manual,
        ),
      );
      await tester.pumpAndSettle();

      // Idle — verify mode switcher and schedule chip sit inside header at 440x460.
      manual.setTestState(PomodoroState.initial(config: cfg));
      await tester.pump();
      expect(tester.takeException(), isNull, reason: 'idle ${palette.id}');
      expect(
        find.descendant(
          of: find.byKey(TimerScreen.headerKey),
          matching: find.byKey(const ValueKey('pomodoro-schedule-chip')),
        ),
        findsOneWidget,
      );

      // Focus running
      manual.setTestState(
        PomodoroState.initial(config: cfg).copyWith(
          phase: PomodoroPhase.focus,
          remainingMs: 20 * 60000,
          phaseTotalMs: 25 * 60000,
          phaseEndsAt: DateTime.now().add(const Duration(minutes: 20)),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull, reason: 'focus ${palette.id}');
      expect(find.text('PAUSE'), findsOneWidget);

      // Break running + Skip Break
      manual.setTestState(
        PomodoroState.initial(config: cfg).copyWith(
          phase: PomodoroPhase.shortBreak,
          remainingMs: 4 * 60000,
          phaseTotalMs: 5 * 60000,
          phaseEndsAt: DateTime.now().add(const Duration(minutes: 4)),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull, reason: 'break ${palette.id}');
      expect(find.text('SKIP BREAK'), findsOneWidget);

      // Awaiting next phase + ringing alarm -> Dismiss -> Stop
      manual.setTestState(
        PomodoroState.initial(config: cfg).copyWith(
          phase: PomodoroPhase.shortBreak,
          remainingMs: 5 * 60000,
          phaseTotalMs: 5 * 60000,
          awaitingNextPhase: true,
          isAlarmRinging: true,
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull, reason: 'awaiting ${palette.id}');
      expect(find.byKey(const ValueKey('pomodoro-dismiss-alarm')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('pomodoro-dismiss-alarm')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(manual.state.isAlarmRinging, isFalse);

      await tester.tap(find.text('STOP'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(manual.state.phase, PomodoroPhase.idle);
    }
  });

  testWidgets('Dismiss alarm pill renders and works when idle with ringing alarm after final cycle', (tester) async {
    tester.view.physicalSize = const Size(820, 560);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final prefs = await SharedPreferences.getInstance();
    final alerts = _FakeAlertService();
    final manual = _ManualPomodoroNotifier(alertService: alerts, prefs: prefs);
    const cfg = PomodoroConfig(enabled: true, focusMinutes: 25, shortBreakMinutes: 5);

    await tester.pumpWidget(
      _wrapApp(
        prefs: prefs,
        alerts: alerts,
        palette: DeskyThemePalette.amoledLilac,
        home: const TimerScreen(),
        pomodoroOverride: manual,
      ),
    );
    await tester.pumpAndSettle();

    manual.setTestState(
      PomodoroState.initial(config: cfg).copyWith(
        phase: PomodoroPhase.idle,
        isAlarmRinging: true,
      ),
    );
    await tester.pump();

    expect(find.byKey(const ValueKey('pomodoro-dismiss-alarm')), findsOneWidget);
    expect(find.byType(ElevatedButton), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('pomodoro-dismiss-alarm')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(manual.state.isAlarmRinging, isFalse);
    expect(alerts.stopCalls, greaterThan(0));
    expect(alerts.stopFlashCalls, greaterThan(0));
    expect(find.byKey(const ValueKey('pomodoro-dismiss-alarm')), findsNothing);
  });
}
