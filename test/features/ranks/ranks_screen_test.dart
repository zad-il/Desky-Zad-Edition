import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:desky/core/localization/app_translation.dart';
import 'package:desky/data/models/user_model.dart';
import 'package:desky/data/repositories/auth_repository.dart';
import 'package:desky/data/repositories/rank_repository.dart';
import 'package:desky/features/auth/auth_notifier.dart';
import 'package:desky/features/ranks/ranks_screen.dart';
import 'package:desky/features/ranks/widgets/study_calendar.dart';

class FakeRankRepository extends RankRepository {
  final List<String> requestedStarts = [];
  final Map<String, dynamic> mockStats;

  FakeRankRepository({Map<String, dynamic>? mockStats})
      : mockStats = mockStats ?? const {'s': true, 'ls': [], 'ss': []};

  @override
  Future<({Map<String, dynamic> data, bool succeeded})> fetchUserStatsResult({
    required int userId,
    required String startDate,
    required String endDate,
  }) async {
    requestedStarts.add(startDate);
    return (data: mockStats, succeeded: true);
  }
}

void main() {
  const mockUser = UserModel(
    id: 42,
    name: 'Test User',
    email: 'test@example.com',
    studiconId: 1,
    jwtToken: 'dummy_token',
  );

  testWidgets('RanksScreen renders Calendar only without secondary TabBar', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final now = DateTime.now();
    final todayStr =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    final repo = FakeRankRepository(
      mockStats: {
        's': true,
        'ls': [
          {'dt': todayStr, 'sm': 7200000},
        ],
        'ss': [],
      },
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          rankRepositoryProvider.overrideWithValue(repo),
          authStateProvider.overrideWith(
            (ref) => AuthNotifier(AuthRepository())..state = const AuthState(user: mockUser),
          ),
          appTranslationProvider.overrideWith(
            (ref) => AppTranslationNotifier(ref)..state = const AppTranslation(languageCode: 'en'),
          ),
        ],
        child: MaterialApp(
          theme: ThemeData(splashFactory: InkRipple.splashFactory),
          home: const RanksScreen(),
        ),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(AppBar), findsNothing);
    expect(find.byType(TabBar), findsNothing);
    expect(find.byType(StudyCalendar), findsOneWidget);
    expect(find.text('2h 0m'), findsOneWidget);
    expect(repo.requestedStarts, isNotEmpty);

    final initialQuarterStart = repo.requestedStarts.first;
    final initialCount = repo.requestedStarts.length;

    // Navigate back up to 3 months to cross into the previous quarter.
    int stepsBack = 0;
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byIcon(Icons.chevron_left));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      stepsBack++;
      if (repo.requestedStarts.last != initialQuarterStart) break;
    }
    expect(repo.requestedStarts.length, equals(initialCount + 1));

    // Navigating forward back into the cached current quarter makes no extra call.
    final countBeforeReturn = repo.requestedStarts.length;
    for (var i = 0; i < stepsBack; i++) {
      await tester.tap(find.byIcon(Icons.chevron_right));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(repo.requestedStarts.length, equals(countBeforeReturn));
  });
}
