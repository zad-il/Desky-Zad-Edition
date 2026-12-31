import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:desky/core/localization/app_translation.dart';
import 'package:desky/data/models/group_model.dart';
import 'package:desky/data/models/group_member_model.dart';
import 'package:desky/data/models/user_model.dart';
import 'package:desky/data/repositories/auth_repository.dart';
import 'package:desky/data/repositories/group_repository.dart';
import 'package:desky/features/auth/auth_notifier.dart';
import 'package:desky/features/groups/group_detail_screen.dart';

class FakeGroupDetailRepository extends GroupRepository {
  final List<GroupMemberModel> mockMembers;

  FakeGroupDetailRepository({
    this.mockMembers = const [],
  });

  @override
  Future<GroupListResult> fetchMembersResult(
    int groupId, {
    int countryId = 23,
    int version = 810041,
  }) async =>
      (items: mockMembers, succeeded: true, isAuthError: false);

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
      (items: mockMembers, succeeded: true, isAuthError: false);
}

void main() {
  testWidgets('GroupDetailScreen renders member list',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    const group = GroupModel(
      id: 101,
      name: 'Grupo de Estudos 101',
      category: 'Exatas',
      dailyGoalHours: 8,
      membersCount: 2,
      maxCapacity: 20,
      isPrivate: false,
      leaderName: 'Líder',
      leaderUserId: 1,
    );

    final members = [
      const GroupMemberModel(
        userId: 1,
        name: 'Líder do Grupo',
        studiconId: 5,
        isStudying: false,
        studyMs: 14400000,
        hasCustomAvatar: false,
      ),
      const GroupMemberModel(
        userId: 2,
        name: 'Membro Regular',
        studiconId: 10,
        isStudying: true,
        studyMs: 7200000,
        hasCustomAvatar: false,
      ),
    ];

    final fakeRepo = FakeGroupDetailRepository(
      mockMembers: members,
    );

    final mockUser = const UserModel(
      id: 1,
      name: 'Líder do Grupo',
      email: 'lider@example.com',
      studiconId: 5,
      jwtToken: 'dummy_token',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          groupRepositoryProvider.overrideWithValue(fakeRepo),
          appTranslationProvider.overrideWith(
            (ref) => AppTranslationNotifier(ref)
              ..state = const AppTranslation(languageCode: 'en'),
          ),
          authStateProvider.overrideWith(
            (ref) => AuthNotifier(AuthRepository())
              ..state = AuthState(user: mockUser),
          ),
        ],
        child: MaterialApp(
          theme: ThemeData(splashFactory: InkRipple.splashFactory),
          home: GroupDetailScreen(group: group),
        ),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Grupo de Estudos 101'), findsOneWidget);
    expect(find.text('Líder do Grupo'), findsWidgets);
    expect(find.textContaining('1 Studying Now'), findsOneWidget);
    expect(find.text('Studying Now (1)'), findsOneWidget);
  });

  testWidgets(
      'GroupMemberModel parses ranking time in seconds and milliseconds correctly',
      (tester) async {
    final memberWithSeconds = GroupMemberModel.fromJson({
      'ud': 10,
      'n': 'Estudante Segundos',
      'st': 7200, // 2 hours in seconds
      'sd': 5,
    });
    expect(memberWithSeconds.studyMs, 7200000);

    final memberWithMs = GroupMemberModel.fromJson({
      'ud': 11,
      'n': 'Estudante Ms',
      'sm': 18000000, // 5 hours in ms
      'sd': 6,
    });
    expect(memberWithMs.studyMs, 18000000);
  });

  // The member list is polled every 30 seconds, so a stopped session can still
  // arrive as "studying" from the server. Your own row must follow the local
  // timer instead, or the group keeps showing you (and counting) as studying.
  testWidgets('your own card follows the local timer, not the stale server row',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    const group = GroupModel(
      id: 101,
      name: 'Grupo',
      category: 'Exatas',
      dailyGoalHours: 8,
      membersCount: 2,
      maxCapacity: 20,
      isPrivate: false,
      leaderName: 'Líder',
      leaderUserId: 1,
    );

    // The server says the current user (id 1) is studying, but the local timer
    // is idle: the stale row must not win.
    final members = [
      const GroupMemberModel(
        userId: 1,
        name: 'Eu Mesmo',
        studiconId: 5,
        isStudying: true,
        studyMs: 14400000,
        hasCustomAvatar: false,
      ),
      const GroupMemberModel(
        userId: 2,
        name: 'Colega',
        studiconId: 10,
        isStudying: false,
        studyMs: 0,
        hasCustomAvatar: false,
      ),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          groupRepositoryProvider.overrideWithValue(
            FakeGroupDetailRepository(mockMembers: members),
          ),
          appTranslationProvider.overrideWith(
            (ref) => AppTranslationNotifier(ref)
              ..state = const AppTranslation(languageCode: 'en'),
          ),
          authStateProvider.overrideWith(
            (ref) => AuthNotifier(AuthRepository())
              ..state = const AuthState(
                  user: UserModel(
                id: 1,
                name: 'Eu Mesmo',
                email: 'eu@example.com',
                studiconId: 5,
                jwtToken: 'dummy_token',
              )),
          ),
        ],
        child: MaterialApp(
          home: GroupDetailScreen(group: group),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    // Nobody is studying locally, so the header counts zero active members and
    // the stale "is: true" row does not keep the user in the studying section.
    expect(find.textContaining('0 Studying Now'), findsOneWidget);
    expect(find.textContaining('1 Studying Now'), findsNothing);
    expect(find.text('Eu Mesmo'), findsWidgets);
  });
}
