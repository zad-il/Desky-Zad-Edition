import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:desky/core/localization/app_translation.dart';
import 'package:desky/data/models/user_model.dart';
import 'package:desky/data/repositories/auth_repository.dart';
import 'package:desky/data/repositories/settings_repository.dart';
import 'package:desky/features/auth/auth_notifier.dart';
import 'package:desky/features/settings/settings_notifier.dart';
import 'package:desky/features/profile/profile_screen.dart';

const mockUser = UserModel(
  id: 1,
  name: 'Estudante Focado',
  email: 'foco@desky.com',
  statusMessage: 'Rumo à aprovação!',
  categoryName: 'Medicina',
  studiconId: 1,
  jwtToken: 'dummy_token',
  flamesBalance: 150,
);

Future<void> _pumpProfile(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1280, 1400);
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
        authStateProvider.overrideWith(
          (ref) => AuthNotifier(AuthRepository())..state = const AuthState(user: mockUser),
        ),
        settingsNotifierProvider.overrideWith(
          (ref) => SettingsNotifier(SettingsRepository()),
        ),
      ],
      child: MaterialApp(
        theme: ThemeData(splashFactory: InkRipple.splashFactory),
        home: const ProfileScreen(),
      ),
    ),
  );

  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  testWidgets('ProfileScreen renders user profile information and settings options', (tester) async {
    await _pumpProfile(tester);

    expect(find.text('Estudante Focado'), findsOneWidget);
    expect(find.text('foco@desky.com'), findsOneWidget);
    expect(find.textContaining('Rumo à aprovação!'), findsOneWidget);
    expect(find.byIcon(Icons.logout_rounded), findsOneWidget);
  });

  testWidgets('ProfileScreen Danger Zone has Log out directly above Delete My Account', (tester) async {
    await _pumpProfile(tester);

    final logoutTile = find.text('Log out');
    final deleteTile = find.text('Delete My Account');
    expect(logoutTile, findsOneWidget);
    expect(deleteTile, findsOneWidget);
    expect(tester.getTopLeft(logoutTile).dy, lessThan(tester.getTopLeft(deleteTile).dy));
    expect(find.byIcon(Icons.logout_rounded), findsOneWidget);
  });

  testWidgets('ProfileScreen inlines Font, Study Day Start and Show break time controls', (tester) async {
    await _pumpProfile(tester);

    final themeTile = find.text('Appearance & Theme');
    final fontTile = find.text('Font');
    final dayStartTile = find.text('Study Day Start (Reset)');
    expect(fontTile, findsOneWidget);
    expect(find.text('System Default'), findsWidgets);
    expect(tester.getTopLeft(themeTile).dy, lessThan(tester.getTopLeft(fontTile).dy));
    expect(tester.getTopLeft(fontTile).dy, lessThan(tester.getTopLeft(dayStartTile).dy));
    expect(dayStartTile, findsOneWidget);
    expect(find.text('Show break time'), findsOneWidget);
    expect(find.byType(DropdownButton<String>), findsOneWidget);
    expect(find.byType(DropdownButton<int>), findsOneWidget);
    expect(find.byType(SwitchListTile), findsOneWidget);

    final fontDropdown = tester.widget<DropdownButton<String>>(
      find.byType(DropdownButton<String>),
    );
    expect(fontDropdown.items?.length, equals(12));
    expect(fontDropdown.menuMaxHeight, equals(320));
    expect(fontDropdown.focusColor, equals(Colors.transparent));
    expect(fontDropdown.focusNode?.skipTraversal, isTrue);

    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.tap(find.text('Candara').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump();

    expect(find.text('Candara'), findsWidgets);
    expect(fontDropdown.focusNode?.hasFocus ?? false, isFalse);
    expect(fontDropdown.focusNode?.hasPrimaryFocus ?? false, isFalse);
  });
}
