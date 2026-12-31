import 'dart:async';
import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:screen_retriever/screen_retriever.dart';
import 'package:window_manager/window_manager.dart';
import 'core/config/env_config.dart';
import 'core/diagnostics/crash_log.dart';
import 'core/network/app_freshness_coordinator.dart';
import 'core/network/connection_controller.dart';
import 'core/services/windows_alert_service.dart';
import 'core/window/app_visibility_provider.dart';
import 'core/window/window_state.dart';
import 'core/window/window_state_store.dart';
import 'core/storage/secure_storage.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_text_styles.dart';
import 'core/theme/app_theme.dart';
import 'core/router/app_router.dart';
import 'features/auth/auth_notifier.dart';
import 'features/pomodoro/pomodoro_notifier.dart';
import 'features/settings/settings_notifier.dart';
import 'features/settings/theme_notifier.dart';
import 'features/timer/timer_notifier.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Keep decoded images tightly bounded (default is 100 MB / 1000 images).
  PaintingBinding.instance.imageCache.maximumSizeBytes = 16 << 20;
  PaintingBinding.instance.imageCache.maximumSize = 80;
  // Uncaught errors go, redacted and size-bounded, to crash.log in the app
  // support folder.
  await CrashLog.install();

  await EnvConfig.init();
  // Linux without a keyring would abort inside the keyring plugin.
  await initSecureStorage();
  await initializeDateFormatting();

  // Preload SharedPreferences for instant, synchronous settings hydration
  final prefs = await SharedPreferences.getInstance();

  // Initialize Desktop Window Manager
  await windowManager.ensureInitialized();

  // Restaura o tamanho/estado salvos e, principalmente, limita tudo a area util
  // do monitor ATUAL: em telas 720p o tamanho padrao (1280x800) ficava mais alto
  // que a tela e, como a barra de titulo e desenhada pelo app (janela sem
  // moldura), ela abria fora da tela. O mesmo limite protege quem trocou de
  // monitor ou de resolucao desde a ultima execucao.
  final windowStateStore = WindowStateStore(prefs: prefs);
  final storedSize = await windowStateStore.readSize();
  Size? visibleArea;
  var displays = <Rect>[];
  try {
    final all = await screenRetriever.getAllDisplays();
    displays = [
      for (final d in all)
        (d.visiblePosition ?? Offset.zero) & (d.visibleSize ?? d.size),
    ];
    final display = await screenRetriever.getPrimaryDisplay();
    visibleArea = display.visibleSize ?? display.size;
  } catch (_) {
    // Sem informacao do monitor: resolveWindowState usa o tamanho padrao.
  }
  // Reopen on the monitor it was closed on, at the same place; the size is
  // limited by THAT monitor, not the primary one.
  final placement = resolveWindowPlacement(
    storedPosition: await windowStateStore.readPosition(),
    size: storedSize ?? kDefaultWindowSize,
    displays: displays,
  );
  final restoredWindow = resolveWindowState(
    storedSize: storedSize,
    storedMaximized: await windowStateStore.readMaximized(),
    visibleArea: placement.display?.size ?? visibleArea,
  );

  final windowOptions = WindowOptions(
    size: restoredWindow.size,
    minimumSize: restoredWindow.minimumSize,
    center: placement.position == null,
    backgroundColor:
        Platform.isMacOS ? AppColors.background : Colors.transparent,
    skipTaskbar: false,
    titleBarStyle: TitleBarStyle.hidden,
    title: 'Desky - Focus & Study Timer',
  );

  windowManager.waitUntilReadyToShow(windowOptions, () async {
    if (Platform.isWindows) {
      await windowManager.setAsFrameless();
    }
    if (placement.position != null) {
      try {
        await windowManager
            .setBounds(placement.position! & restoredWindow.size);
      } catch (_) {}
    }
    await windowManager.show();
    await windowManager.focus();
    await windowManager.setPreventClose(true);
    if (restoredWindow.maximized) {
      try {
        await windowManager.maximize();
      } catch (_) {}
    }
  });

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
      child: const DeskyApp(),
    ),
  );
}

class DeskyApp extends ConsumerStatefulWidget {
  const DeskyApp({super.key});

  @override
  ConsumerState<DeskyApp> createState() => _DeskyAppState();
}

class _DeskyAppState extends ConsumerState<DeskyApp>
    with WindowListener, WidgetsBindingObserver {
  bool _isExiting = false;
  StreamSubscription<ProcessSignal>? _sigtermSub;
  StreamSubscription<ProcessSignal>? _sigintSub;

  /// O resize dispara a cada quadro, entao gravar em disco e adiado (debounce).
  static const Duration _windowStateDebounceDelay = Duration(milliseconds: 400);
  Timer? _windowStateDebounce;
  WindowStateStore? _windowStateStore;
  Size _lastNormalSize = kDefaultWindowSize;
  Offset? _lastNormalPosition;
  bool _lastMaximized = false;

  WindowStateStore get _windowStore => _windowStateStore ??= WindowStateStore(
        prefs: ref.read(sharedPreferencesProvider),
      );

  @override
  void initState() {
    super.initState();
    _primeWindowState();
    windowManager.addListener(this);
    WidgetsBinding.instance.addObserver(this);
    _setupSignalHandlers();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        await windowManager.show();
        await windowManager.focus();
        await windowManager.setPreventClose(true);
      } catch (_) {}
      ref.read(authStateProvider.notifier).checkAuthStatus();
    });
  }

  void _setupSignalHandlers() {
    if (!Platform.isWindows) {
      try {
        _sigtermSub = ProcessSignal.sigterm.watch().listen((_) async {
          await _handleAppExit();
        });
        _sigintSub = ProcessSignal.sigint.watch().listen((_) async {
          await _handleAppExit();
        });
      } catch (_) {}
    }
  }

  @override
  void dispose() {
    _windowStateDebounce?.cancel();
    _sigtermSub?.cancel();
    _sigintSub?.cancel();
    windowManager.removeListener(this);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _handleAppExit() async {
    if (_isExiting) return;
    _isExiting = true;
    // Antes de qualquer coisa: guarda tamanho/estado da janela.
    await _saveWindowState();
    try {
      final alerts = ref.read(windowsAlertServiceProvider);
      if (alerts.isAlarmActive) {
        await alerts
            .stopAlarm()
            .timeout(const Duration(milliseconds: 500), onTimeout: () {});
      }
      if (alerts.isFlashing) {
        await alerts
            .stopFlash()
            .timeout(const Duration(milliseconds: 500), onTimeout: () {});
      }
    } catch (_) {}
    try {
      final timerNotifier = ref.read(timerNotifierProvider.notifier);
      final timerState = ref.read(timerNotifierProvider);
      final hasActiveSession = timerState.isRunning ||
          timerState.isPaused ||
          timerState.sessionStartAt != null ||
          (timerState.sessionElapsedMs - timerState.lastSyncedSessionElapsedMs >
              0);

      if (hasActiveSession) {
        await timerNotifier
            .stopStudy(timeout: const Duration(seconds: 4))
            .timeout(
              const Duration(seconds: 5),
              onTimeout: () => null,
            );
      }
    } catch (_) {}

    try {
      await windowManager.destroy();
    } catch (_) {}

    exit(0);
  }

  Future<void> _primeWindowState() async {
    try {
      _lastMaximized = await windowManager.isMaximized();
      if (!_lastMaximized) {
        final b = await windowManager.getBounds();
        _lastNormalSize = b.size;
        _lastNormalPosition = b.topLeft;
      }
    } catch (_) {}
  }

  /// Grava o estado com o tamanho "normal": o de uma janela maximizada nunca e
  /// salvo como tamanho de restauracao.
  ///
  /// The position is saved too, so the window reopens on the same monitor and
  /// spot.
  Future<void> _saveWindowState() async {
    try {
      final maximized = await windowManager.isMaximized();
      if (!maximized) {
        final b = await windowManager.getBounds();
        _lastNormalSize = b.size;
        _lastNormalPosition = b.topLeft;
      }
      _lastMaximized = maximized;
      await _windowStore.save(
          size: _lastNormalSize,
          maximized: maximized,
          position: _lastNormalPosition);
    } catch (_) {}
  }

  void _scheduleWindowStateSave() {
    _windowStateDebounce?.cancel();
    _windowStateDebounce = Timer(_windowStateDebounceDelay, () {
      _saveWindowState();
    });
  }

  @override
  void onWindowResize() {
    _scheduleWindowStateSave();
  }

  @override
  void onWindowMoved() {
    _scheduleWindowStateSave();
  }

  @override
  void onWindowMaximize() {
    _lastMaximized = true;
    _saveWindowState();
  }

  @override
  void onWindowUnmaximize() {
    _lastMaximized = false;
    _saveWindowState();
  }

  @override
  void onWindowClose() async {
    await _handleAppExit();
  }

  void _trimImageCache() {
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
  }

  void _enterBackground() {
    if (!mounted) return;
    try {
      if (!ref.read(appInBackgroundProvider)) {
        ref.read(appInBackgroundProvider.notifier).state = true;
      }
      ref.read(connectionControllerProvider.notifier).setForeground(false);
      if (ref.exists(timerNotifierProvider)) {
        ref.read(timerNotifierProvider.notifier).setBackgrounded(true);
      }
      if (ref.exists(pomodoroNotifierProvider)) {
        ref.read(pomodoroNotifierProvider.notifier).setBackgrounded(true);
      }
    } catch (_) {}
  }

  void _exitBackground() {
    if (!mounted) return;
    try {
      if (!ref.read(appInBackgroundProvider)) return;
      ref.read(appInBackgroundProvider.notifier).state = false;
      ref.read(connectionControllerProvider.notifier).setForeground(true);
      if (ref.exists(timerNotifierProvider)) {
        ref.read(timerNotifierProvider.notifier).setBackgrounded(false);
      }
      if (ref.exists(pomodoroNotifierProvider)) {
        ref.read(pomodoroNotifierProvider.notifier).setBackgrounded(false);
      }
    } catch (_) {}
  }

  @override
  void onWindowMinimize() {
    _trimImageCache();
    _enterBackground();
  }

  @override
  void onWindowRestore() {
    _exitBackground();
    try {
      if (ref.exists(pomodoroNotifierProvider)) {
        ref.read(pomodoroNotifierProvider.notifier).syncClock();
      }
    } catch (_) {}
  }

  @override
  void onWindowFocus() {
    _exitBackground();
    try {
      ref.read(windowsAlertServiceProvider).markWindowFocused();
      if (ref.exists(pomodoroNotifierProvider)) {
        ref.read(pomodoroNotifierProvider.notifier).syncClock();
      }
    } catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _trimImageCache();
      _enterBackground();
    } else if (state == AppLifecycleState.resumed) {
      _exitBackground();
      try {
        if (ref.exists(pomodoroNotifierProvider)) {
          ref.read(pomodoroNotifierProvider.notifier).syncClock();
        }
        ref
            .read(appFreshnessCoordinatorProvider)
            .refreshAll(triggeredByReconnect: false);
      } catch (_) {}
    }
  }

  @override
  void didChangePlatformBrightness() {
    ref.read(themeNotifierProvider.notifier).updateSystemBrightness();
    super.didChangePlatformBrightness();
  }

  @override
  Future<AppExitResponse> didRequestAppExit() async {
    await _handleAppExit();
    return AppExitResponse.exit;
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<bool>(
      authStateProvider.select((s) => s.isAuthenticated),
      (prev, next) {
        if (prev == false && next == true) {
          ref.read(connectionControllerProvider.notifier).resetAuthSession();
        }
      },
    );
    ref.listen<ConnectionStatus>(
      connectionControllerProvider.select((s) => s.status),
      (prev, next) {
        if (prev == ConnectionStatus.offline &&
            next == ConnectionStatus.online) {
          ref
              .read(appFreshnessCoordinatorProvider)
              .refreshAll(triggeredByReconnect: true);
        }
      },
    );
    final router = ref.watch(routerProvider);
    final currentPalette = ref.watch(themeNotifierProvider);
    final appFont = ref.watch(settingsNotifierProvider.select((s) => s.appFont));

    return MaterialApp.router(
      title: 'Desky',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.buildTheme(
        currentPalette,
        fontFamily: effectiveAppFontFamily(appFont),
      ),
      locale: const Locale('en'),
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('en', 'US'),
        Locale('en'),
      ],
      routerConfig: router,
      builder: (context, child) {
        return Directionality(
          textDirection: TextDirection.ltr,
          child: DragToResizeArea(
            child: Material(
              color: currentPalette.background,
              clipBehavior: Clip.antiAlias,
              child: Overlay(
                initialEntries: [
                  OverlayEntry(
                    builder: (context) => child ?? const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
