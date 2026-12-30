import 'dart:async';
import 'dart:io';
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:screen_retriever/screen_retriever.dart';
import 'package:window_manager/window_manager.dart';
import 'core/config/env_config.dart';
import 'core/diagnostics/crash_log.dart';
import 'core/window/overlay_window_channel.dart';
import 'core/window/window_state.dart';
import 'core/window/window_state_store.dart';
import 'core/services/discord_rpc_coordinator.dart';
import 'core/services/discord_rpc_service.dart';
import 'core/storage/secure_storage.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/resolved_theme_fonts.dart';
import 'core/router/app_router.dart';
import 'core/localization/app_translation.dart';
import 'features/auth/auth_notifier.dart';
import 'features/settings/settings_notifier.dart';
import 'features/settings/theme_notifier.dart';
import 'features/timer/focus_mode_notifier.dart';
import 'features/timer/timer_notifier.dart';
import 'shared/widgets/app_title_bar.dart';
import 'shared/widgets/global_theme_background.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Keep decoded images bounded (default is 100 MB): the app shows many small
  // avatars, so a smaller cache keeps the desktop footprint low.
  PaintingBinding.instance.imageCache.maximumSizeBytes = 48 << 20;
  // Uncaught errors go, redacted and size-bounded, to crash.log in the app
  // support folder.
  await CrashLog.install();

  await EnvConfig.init();
  // Linux without a keyring would abort inside the keyring plugin.
  await initSecureStorage();
  await initializeDateFormatting();

  LicenseRegistry.addLicense(() async* {
    final license = await rootBundle.loadString('assets/fonts/OFL.txt');
    yield LicenseEntryWithLineBreaks(['Noto Color Emoji'], license);
  });

  // Preload SharedPreferences for instant, synchronous settings and language hydration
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
    // OBS overlay mode lives in the native runner; keep it in sync.
    ref.listenManual<bool>(
      settingsNotifierProvider.select((s) => s.obsOverlayMode),
      (_, enabled) => OverlayWindowChannel.setOverlayMode(enabled),
      fireImmediately: true,
    );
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
      ref.read(discordRpcCoordinatorProvider);
      // Make the OBS overlay interception discoverable: with the mode on, every
      // minimize request (title bar button, taskbar click, Alt+Space) silently
      // becomes "send to back", which reads as "the app cannot be minimized".
      // Say it once per launch and offer the switch right there.
      Future<void>.delayed(const Duration(seconds: 3), () {
        if (!mounted || _isExiting) return;
        if (!ref.read(settingsNotifierProvider).obsOverlayMode) return;
        final context = rootNavigatorKey.currentContext;
        if (context == null || !context.mounted) return;
        final t = ref.read(appTranslationProvider);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            width: 520,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 10),
            content: Text(
              t.tr(
                'obs_overlay_minimize_hint',
                fallback:
                    'OBS overlay mode is on: minimize requests are sent to the back of the z-order so the OBS capture keeps running.',
              ),
            ),
            action: SnackBarAction(
              label: t.tr(
                'obs_overlay_disable_action',
                fallback: 'Disable now',
              ),
              onPressed: () => ref
                  .read(settingsNotifierProvider.notifier)
                  .toggleObsOverlayMode(false),
            ),
          ),
        );
      });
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
      final timerNotifier = ref.read(timerNotifierProvider.notifier);
      final timerState = ref.read(timerNotifierProvider);
      final hasActiveSession = timerState.isRunning ||
          timerState.isPaused ||
          timerState.sessionStartAt != null ||
          (timerState.sessionElapsedMs - timerState.lastSyncedSessionElapsedMs >
              0);

      if (hasActiveSession) {
        await timerNotifier.stopStudy().timeout(
              const Duration(seconds: 4),
              onTimeout: () => null,
            );
      }
    } catch (_) {}

    try {
      final rpcService = ref.read(discordRpcServiceProvider);
      await rpcService.clearPresence();
      rpcService.dispose();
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
  /// spot. The mini player and full screen are temporary: their bounds are
  /// never saved over the normal ones.
  Future<void> _saveWindowState() async {
    try {
      final focus = ref.read(focusModeProvider);
      if (focus.isMiniPlayer || focus.isFullscreen) return;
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

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      try {
        ref.read(timerNotifierProvider.notifier).reconcileWithServer();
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

  /// Copia a paleta com o fundo transparente: com a imagem global ativa,
  /// pintar a cor solida por cima esconderia a foto. Superficies de leitura
  /// (cards, dialogs, inputs) mantem suas cores opacas.
  DeskyThemePalette _paletteWithTransparentBackground(
    DeskyThemePalette palette,
  ) {
    return DeskyThemePalette(
      id: palette.id,
      nameKey: palette.nameKey,
      background: Colors.transparent,
      surface: palette.surface,
      surfaceLight: palette.surfaceLight,
      card: palette.card,
      border: palette.border,
      primary: palette.primary,
      primaryDark: palette.primaryDark,
      primaryLight: palette.primaryLight,
      accent: palette.accent,
      accentDark: palette.accentDark,
      outline: palette.outline,
      textPrimary: palette.textPrimary,
      textSecondary: palette.textSecondary,
      textMuted: palette.textMuted,
      heatmapL1: palette.heatmapL1,
      heatmapL2: palette.heatmapL2,
      heatmapL3: palette.heatmapL3,
      heatmapL4: palette.heatmapL4,
      brightness: palette.brightness,
    );
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    final translation = ref.watch(appTranslationProvider);
    final currentPalette = ref.watch(themeNotifierProvider);
    // Async-safe: nenhum await no build. O primeiro frame renderiza sem
    // tipografia/imagem (AsyncLoading => null) e o MaterialApp e
    // reconstruido quando os FutureProviders carregam.
    final typography = ref.watch(resolvedThemeTypographyProvider).valueOrNull;
    final backgroundFile =
        ref.watch(customThemeBackgroundImageProvider).valueOrNull;
    // Com a imagem ativa, a cor solida do tema vira transparente para nao
    // esconde-la (o canvas Material permanece solido, atras da imagem).
    // Sem custom, preset ou arquivo ausente: paleta intacta.
    final effectivePalette = backgroundFile == null
        ? currentPalette
        : _paletteWithTransparentBackground(currentPalette);

    return MaterialApp.router(
      title: 'Desky',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.buildTheme(effectivePalette, typography: typography),
      locale: Locale(translation.languageCode.split('-').first),
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('pt', 'BR'),
        Locale('pt'),
        Locale('en', 'US'),
        Locale('en'),
        Locale('es', 'ES'),
        Locale('es'),
        Locale('ko', 'KR'),
        Locale('ko'),
        Locale('ja', 'JP'),
        Locale('ja'),
        Locale('zh', 'CN'),
        Locale('zh', 'TW'),
        Locale('zh'),
      ],
      routerConfig: router,
      builder: (context, child) {
        return Directionality(
          textDirection: TextDirection.ltr,
          child: DragToResizeArea(
            child: Material(
              color: currentPalette.background,
              clipBehavior: Clip.antiAlias,
              child: GlobalThemeBackground(
                child: Overlay(
                  initialEntries: [
                    OverlayEntry(
                      builder: (context) => Column(
                        children: [
                          const AppTitleBar(title: 'Desky'),
                          Expanded(child: child ?? const SizedBox.shrink()),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
