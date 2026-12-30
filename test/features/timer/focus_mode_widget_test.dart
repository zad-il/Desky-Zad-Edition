import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:desky/core/localization/app_translation.dart';
import 'package:desky/features/timer/focus_mode_notifier.dart';
import 'package:desky/shared/widgets/app_shell.dart';
import 'package:desky/shared/widgets/app_title_bar.dart';
import 'package:desky/shared/widgets/classic_top_tabs.dart';

void main() {
  testWidgets('AppShell shows unified top bar tabs when not in mini player', (tester) async {
    tester.view.physicalSize = const Size(820, 560);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appTranslationProvider.overrideWith(
            (ref) => AppTranslationNotifier(ref)..state = const AppTranslation(languageCode: 'en'),
          ),
          focusModeProvider.overrideWith((ref) => FocusModeNotifier()),
        ],
        child: MaterialApp(
          theme: ThemeData(splashFactory: InkRipple.splashFactory),
          home: const AppShell(
            currentRoute: '/home',
            child: Text('Timer Screen Body'),
          ),
        ),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Timer Screen Body'), findsOneWidget);
    expect(find.byType(ClassicTopTabs), findsOneWidget);
    expect(find.byType(AppTitleBar), findsOneWidget);
    expect(find.text('Exit Focus'), findsNothing);
  });

  testWidgets('AppShell hides tabs and keeps minimal window bar in mini player', (tester) async {
    tester.view.physicalSize = const Size(360, 240);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final focusNotifier = FocusModeNotifier();
    // toggleMiniPlayer invokes window_manager platform channels; run it via
    // runAsync so the MissingPluginException resolves instead of deadlocking
    // FakeAsync before pump().
    await tester.runAsync(() => focusNotifier.toggleMiniPlayer());

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appTranslationProvider.overrideWith(
            (ref) => AppTranslationNotifier(ref)..state = const AppTranslation(languageCode: 'en'),
          ),
          focusModeProvider.overrideWith((ref) => focusNotifier),
        ],
        child: MaterialApp(
          theme: ThemeData(splashFactory: InkRipple.splashFactory),
          home: const AppShell(
            currentRoute: '/home',
            child: Text('Timer Screen Body'),
          ),
        ),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Timer Screen Body'), findsOneWidget);
    expect(find.byType(ClassicTopTabs), findsNothing);
    expect(find.byType(AppTitleBar), findsOneWidget);
    expect(find.text('Exit Focus'), findsNothing);
  });
}
