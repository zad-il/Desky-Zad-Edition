import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:desky/core/localization/app_translation.dart';
import 'package:desky/data/models/group_model.dart';
import 'package:desky/data/models/user_model.dart';
import 'package:desky/data/repositories/auth_repository.dart';
import 'package:desky/features/auth/auth_notifier.dart';
import 'package:desky/features/groups/groups_screen.dart';

class _TrackingAuthNotifier extends AuthNotifier {
  int refreshCalls = 0;

  _TrackingAuthNotifier(UserModel user) : super(AuthRepository()) {
    state = AuthState(user: user);
  }

  @override
  Future<void> refreshUserGroups() async {
    refreshCalls++;
  }
}

void main() {
  testWidgets('GroupsScreen renders joined groups without AppBar or manual refresh and auto-refreshes', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    const mockUser = UserModel(
      id: 1,
      name: 'Test User',
      email: 'test@example.com',
      studiconId: 1,
      jwtToken: 'dummy_token',
      userGroups: [
        GroupModel(
          id: 999,
          name: 'Meu Grupo Atual',
          category: 'Geral',
          dailyGoalHours: 5,
          membersCount: 10,
          maxCapacity: 20,
          isPrivate: false,
          leaderName: 'Eu',
        ),
      ],
    );

    final authNotifier = _TrackingAuthNotifier(mockUser);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appTranslationProvider.overrideWith(
            (ref) => AppTranslationNotifier(ref)..state = const AppTranslation(languageCode: 'en'),
          ),
          authStateProvider.overrideWith((ref) => authNotifier),
        ],
        child: MaterialApp(
          theme: ThemeData(splashFactory: InkRipple.splashFactory),
          home: const GroupsScreen(),
        ),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(AppBar), findsNothing);
    expect(find.byType(TabBar), findsNothing);
    expect(find.byIcon(Icons.refresh), findsNothing);
    expect(find.text('Explore Groups'), findsNothing);
    expect(find.text('Meu Grupo Atual'), findsOneWidget);
    expect(find.text('Open'), findsOneWidget);
    expect(authNotifier.refreshCalls, equals(1));
  });
}
