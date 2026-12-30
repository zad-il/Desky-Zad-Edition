import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/localization/app_translation.dart';
import '../../data/models/group_model.dart';
import '../../data/models/group_member_model.dart';
import '../../data/repositories/group_repository.dart';
import 'lifecycle_poll_coordinator.dart';
import 'widgets/group_studicon_picker_dialog.dart';
import 'widgets/member_live_timer.dart';
import 'widgets/member_sheet.dart';
import '../../shared/widgets/studicon_avatar.dart';
import '../../core/cdn/cdn_resolver.dart';
import '../auth/auth_notifier.dart';
import '../timer/timer_notifier.dart';

final groupRepositoryProvider = Provider<GroupRepository>((ref) {
  return GroupRepository();
});

class GroupDetailScreen extends ConsumerStatefulWidget {
  final GroupModel group;

  const GroupDetailScreen({
    super.key,
    required this.group,
  });

  @override
  ConsumerState<GroupDetailScreen> createState() => _GroupDetailScreenState();
}

class _GroupDetailScreenState extends ConsumerState<GroupDetailScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  Timer? _refreshTimer;
  late final LifecyclePollCoordinator _pollCoordinator;

  List<GroupMemberModel> _members = [];
  List<GroupMemberModel> _groupRanks = [];
  bool _isLoadingMembers = true;
  String _selectedGroupRankPeriod = 'week';

  Future<void> _joinGroup() async {
    final t = ref.read(appTranslationProvider);
    final repo = ref.read(groupRepositoryProvider);
    final success = await repo.joinGroup(widget.group.id);
    if (success) {
      await ref.read(authStateProvider.notifier).refreshUserGroups();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(t.tr('joined_group_success',
                fallback: 'Você entrou no grupo com sucesso!')),
            backgroundColor: context.appPrimary,
          ),
        );
        _loadGroupData();
      }
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(t.tr('joined_group_failed',
                fallback: 'Não foi possível entrar no grupo.')),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  Future<void> _leaveGroup() async {
    final t = ref.read(appTranslationProvider);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: context.appCard,
        title: Text(t.tr('leave_group', fallback: 'Sair do Grupo'),
            style: TextStyle(color: context.appTextPrimary)),
        content: Text(
          t.tr('leave_group_confirm',
              fallback: 'Tem certeza que deseja sair deste grupo?'),
          style: TextStyle(color: context.appTextSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(t.tr('cancel', fallback: 'Cancelar'),
                style: TextStyle(color: context.appTextMuted)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            child: Text(t.tr('leave', fallback: 'Sair'),
                style: TextStyle(color: Colors.black)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      final repo = ref.read(groupRepositoryProvider);
      final success = await repo.leaveGroup(widget.group.id);
      if (success) {
        await ref.read(authStateProvider.notifier).refreshUserGroups();
        if (mounted) {
          Navigator.pop(context);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
                content: Text(t.tr('left_group_success',
                    fallback: 'Você saiu do grupo.'))),
          );
        }
      }
    }
  }

  /// Starts the member poll timer (every 30 s), replacing any previous timer
  /// so a resume cannot stack timers.
  void _startPollTimers() {
    _refreshTimer?.cancel();
    // Auto refresh active members every 30 seconds
    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      _loadMembersSilently();
    });
  }

  /// Stops the poll timer without touching the local per-row counters.
  void _stopPollTimers() {
    _refreshTimer?.cancel();
    _refreshTimer = null;
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _pollCoordinator = LifecyclePollCoordinator(
      onResume: () {
        // Immediate refresh on return, then the normal cadence.
        _loadMembersSilently();
        _startPollTimers();
      },
      onBackground: _stopPollTimers,
    )..attach();
    _loadGroupData();
    _startPollTimers();
  }

  @override
  void dispose() {
    _pollCoordinator.detach();
    _stopPollTimers();
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadGroupData() async {
    setState(() => _isLoadingMembers = true);
    // The member grid is the landing tab. It must not wait for the ranking
    // request, which can take seconds on its own: that tab keeps its own
    // loading state.
    await Future.wait([
      _loadMembersSilently().whenComplete(() {
        if (mounted) setState(() => _isLoadingMembers = false);
      }),
      _loadGroupRanksSilently(),
    ]);
  }

  bool _isLoadingRanks = false;

  Future<void> _loadGroupRanksSilently() async {
    setState(() => _isLoadingRanks = true);
    try {
      final repo = ref.read(groupRepositoryProvider);
      final ranks = await repo.fetchGroupRanks(widget.group.id,
          period: _selectedGroupRankPeriod);
      if (mounted) {
        setState(() {
          _groupRanks = ranks;
          _isLoadingRanks = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingRanks = false);
    }
  }

  Future<void> _loadMembersSilently() async {
    try {
      final repo = ref.read(groupRepositoryProvider);
      final list = await repo.fetchMembers(widget.group.id);
      if (mounted) {
        setState(() => _members = list);
      }
    } catch (_) {}
  }

  Future<void> _shakeUser(GroupMemberModel member) async {
    final t = ref.read(appTranslationProvider);
    final repo = ref.read(groupRepositoryProvider);
    final sent = await repo.shakeMember(
      groupId: widget.group.id,
      targetUserId: member.userId,
      from: ref.read(authStateProvider).user?.name ?? '',
    );

    // The repository answers false instead of throwing, so the old code showed
    // a success message on both branches and a failed nudge looked delivered.
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(sent
            ? '${t.tr("shake_sent_to", fallback: "Chacoalhada enviada para")} ${member.name}! 🔔'
            : t.tr('shake_failed', fallback: 'Could not send the nudge.')),
        backgroundColor: sent ? context.appPrimary : AppColors.error,
      ),
    );
  }

  String _formatMs(int ms) {
    final mins = ms ~/ 60000;
    final h = mins ~/ 60;
    final m = mins % 60;
    return '${h}h ${m}m';
  }

  @override
  Widget build(BuildContext context) {
    // When your own session ends, pull the group data at once instead of
    // waiting for the next 30-second poll, so the server row (and the ranking
    // totals other screens read) catch up with the stop right away.
    ref.listen<bool>(
      timerNotifierProvider.select((state) => state.isRunning),
      (previous, next) {
        if (previous == true && next == false && mounted) {
          _loadMembersSilently();
          _loadGroupRanksSilently();
        }
      },
    );

    // The server row lags behind the local timer by up to one poll interval, so
    // the current user's own row is resolved locally here too: otherwise their
    // card sits in the "studying" section while the card itself says resting.
    // Rebuild whenever the local timer changes so the grid split below and the
    // member cards stay in step with it.
    ref.watch(timerNotifierProvider);
    final studyingMembers =
        _members.where((m) => _rowIsStudying(m) && !_rowIsPaused(m)).toList();
    final todayTotalMs = _members.fold<int>(0, (sum, m) => sum + m.studyMs);
    final activeUser = ref.watch(authStateProvider).user;
    final t = ref.watch(appTranslationProvider);
    final palette = context.palette;
    final isLeader = activeUser != null &&
        (widget.group.leaderUserId == activeUser.id ||
            (widget.group.leaderName.isNotEmpty &&
                widget.group.leaderName == activeUser.name));
    final isMember = activeUser != null &&
        activeUser.userGroups.any((g) => g.id == widget.group.id);

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.group.name,
                style: AppTextStyles.titleLarge
                    .copyWith(color: context.appTextPrimary)),
            Text(
              '${studyingMembers.length} ${t.tr("studying_now", fallback: "studying now")} • ${t.tr("today_total", fallback: "Total Hoje")}: ${_formatMs(todayTotalMs)} • ${t.tr("goal", fallback: "Goal")}: ${widget.group.dailyGoalHours}h/${t.tr("day", fallback: "day")}',
              style: TextStyle(fontSize: 12, color: context.appTextSecondary),
            ),
          ],
        ),
        actions: [
          if (isMember || isLeader)
            IconButton(
              icon: Icon(Icons.face_retouching_natural_outlined,
                  color: context.appPrimary),
              tooltip: t.tr('group_avatar', fallback: 'Avatar do Grupo'),
              onPressed: () async {
                final myMember = _members.firstWhere(
                  (m) => m.userId == activeUser.id,
                  orElse: () => GroupMemberModel(
                    userId: activeUser.id,
                    name: activeUser.name,
                    studiconId: activeUser.studiconId,
                    isStudying: false,
                    studyMs: 0,
                    hasCustomAvatar: false,
                  ),
                );
                final updatedId = await GroupStudiconPickerDialog.show(
                  context,
                  groupId: widget.group.id,
                  groupName: widget.group.name,
                  currentStudiconId: myMember.studiconId,
                  currentNickname: activeUser.name,
                );
                if (updatedId != null) {
                  _loadMembersSilently();
                }
              },
            ),
          if (isMember)
            IconButton(
              icon: const Icon(Icons.exit_to_app, color: AppColors.error),
              tooltip: t.tr('leave_group', fallback: 'Sair do Grupo'),
              onPressed: _leaveGroup,
            )
          else
            TextButton.icon(
              icon: Icon(Icons.group_add, color: context.appPrimary),
              label: Text(t.tr('join', fallback: 'Entrar'),
                  style: TextStyle(
                      color: context.appPrimary, fontWeight: FontWeight.bold)),
              onPressed: _joinGroup,
            ),
          const SizedBox(width: 8),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: palette.primary,
          labelColor: context.appTextPrimary,
          unselectedLabelColor: palette.textSecondary,
          tabs: [
            Tab(text: t.tr('studying_now', fallback: 'Estudando Agora')),
            Tab(text: t.tr('group_ranking', fallback: 'Ranking do Grupo')),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // Tab 1: Studying Now Live Grid
          _isLoadingMembers
              ? const Center(child: CircularProgressIndicator())
              : _buildMembersGridTab(t),

          // Tab 2: Group Rankings
          (() {
            final List<GroupMemberModel> rawFallback;
            if (_selectedGroupRankPeriod == 'day') {
              rawFallback = List<GroupMemberModel>.from(_members)
                ..sort((a, b) => b.studyMs.compareTo(a.studyMs));
            } else {
              rawFallback = <GroupMemberModel>[];
            }
            final displayList =
                _groupRanks.isNotEmpty ? _groupRanks : rawFallback;
            final periodTotalMs =
                displayList.fold<int>(0, (sum, m) => sum + m.studyMs);
            return Column(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  color: palette.surface,
                  child: Row(
                    children: [
                      ChoiceChip(
                        label: Text(t.tr('today', fallback: 'Hoje')),
                        selected: _selectedGroupRankPeriod == 'day',
                        selectedColor: palette.primary,
                        backgroundColor: palette.card,
                        labelStyle: TextStyle(
                            color: _selectedGroupRankPeriod == 'day'
                                ? Theme.of(context).colorScheme.onPrimary
                                : context.appTextMuted),
                        onSelected: (_) {
                          setState(() => _selectedGroupRankPeriod = 'day');
                          _loadGroupRanksSilently();
                        },
                      ),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: Text(t.tr('this_week', fallback: 'Esta Semana')),
                        selected: _selectedGroupRankPeriod == 'week',
                        selectedColor: palette.primary,
                        backgroundColor: palette.card,
                        labelStyle: TextStyle(
                            color: _selectedGroupRankPeriod == 'week'
                                ? Theme.of(context).colorScheme.onPrimary
                                : context.appTextMuted),
                        onSelected: (_) {
                          setState(() => _selectedGroupRankPeriod = 'week');
                          _loadGroupRanksSilently();
                        },
                      ),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: Text(t.tr('this_month', fallback: 'Este Mês')),
                        selected: _selectedGroupRankPeriod == 'month',
                        selectedColor: palette.primary,
                        backgroundColor: palette.card,
                        labelStyle: TextStyle(
                            color: _selectedGroupRankPeriod == 'month'
                                ? Theme.of(context).colorScheme.onPrimary
                                : context.appTextMuted),
                        onSelected: (_) {
                          setState(() => _selectedGroupRankPeriod = 'month');
                          _loadGroupRanksSilently();
                        },
                      ),
                      const Spacer(),
                      Text(
                        _selectedGroupRankPeriod == 'day'
                            ? t.tr('today_total', fallback: 'Total Hoje')
                            : _selectedGroupRankPeriod == 'week'
                                ? t.tr('weekly_total',
                                    fallback: 'Total Semanal')
                                : t.tr('monthly_total',
                                    fallback: 'Total Mensal'),
                        style: TextStyle(
                            color: context.appTextMuted, fontSize: 12),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _formatMs(periodTotalMs),
                        style: TextStyle(
                          color: context.appPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: _isLoadingRanks
                      ? Center(
                          child: CircularProgressIndicator(
                              color: context.appPrimary))
                      : displayList.isEmpty
                          ? Center(
                              child: Text(
                                t.tr('no_records',
                                    fallback:
                                        'Nenhum registro encontrado para este período.'),
                                style: TextStyle(color: context.appTextMuted),
                              ),
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.all(24),
                              itemCount: displayList.length,
                              itemBuilder: (context, index) {
                                final member = displayList[index];
                                return Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  child: Material(
                                    color: palette.card,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      side: BorderSide(color: palette.border),
                                    ),
                                    clipBehavior: Clip.antiAlias,
                                    child: ListTile(
                                      leading: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Container(
                                            width: 28,
                                            height: 28,
                                            alignment: Alignment.center,
                                            decoration: BoxDecoration(
                                              color: index == 0
                                                  ? const Color(0xFFFFD700)
                                                  : index == 1
                                                      ? const Color(0xFFC0C0C0)
                                                      : index == 2
                                                          ? const Color(
                                                              0xFFCD7F32)
                                                          : context.appSurface,
                                              shape: BoxShape.circle,
                                            ),
                                            child: Text(
                                              '${index + 1}',
                                              style: TextStyle(
                                                color: index < 3
                                                    ? Colors.black
                                                    : palette.textPrimary,
                                                fontWeight: FontWeight.bold,
                                                fontSize: 12,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          CircleAvatar(
                                            radius: 20,
                                            backgroundColor: palette.surface,
                                            backgroundImage: ResizeImage(
                                                NetworkImage(member.avatarUrl),
                                                width: 128,
                                                height: 128),
                                          ),
                                        ],
                                      ),
                                      title: Text(
                                        member.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                            color: palette.textPrimary,
                                            fontWeight: FontWeight.w600),
                                      ),
                                      trailing: Text(
                                        _formatMs(member.studyMs),
                                        style: TextStyle(
                                          color: palette.primary,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                ),
              ],
            );
          })(),
        ],
      ),
    );
  }

  /// The server row lags behind the local timer by up to one poll interval, so
  /// the current user's own row is always resolved locally. Without this their
  /// card can sit in the "studying" section while the card itself says resting.
  bool _rowIsStudying(GroupMemberModel member) {
    final me = ref.read(authStateProvider).user?.id;
    if (me != null && member.userId == me) {
      return ref.read(timerNotifierProvider).isRunning;
    }
    return member.isStudying;
  }

  bool _rowIsPaused(GroupMemberModel member) {
    final me = ref.read(authStateProvider).user?.id;
    if (me != null && member.userId == me) {
      return ref.read(timerNotifierProvider).isPaused;
    }
    return member.isPaused;
  }

  Widget _buildMembersGridTab(AppTranslation t) {
    final studyingMembers =
        _members.where((m) => _rowIsStudying(m) && !_rowIsPaused(m)).toList()
          ..sort((a, b) {
            final cmp = b.studyMs.compareTo(a.studyMs);
            if (cmp != 0) return cmp;
            return a.name.compareTo(b.name);
          });

    final restingMembers =
        _members.where((m) => !_rowIsStudying(m) || _rowIsPaused(m)).toList()
          ..sort((a, b) {
            final cmp = b.studyMs.compareTo(a.studyMs);
            if (cmp != 0) return cmp;
            return a.name.compareTo(b.name);
          });

    if (_members.isEmpty) {
      return Center(
        child: Text(
          t.tr('no_group_members', fallback: 'Nenhum membro no grupo ainda.'),
          style: TextStyle(color: context.appTextMuted),
        ),
      );
    }

    return CustomScrollView(
      slivers: [
        if (studyingMembers.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
              child: Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: const BoxDecoration(
                      color: AppColors.success,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${t.tr("studying_now", fallback: "Estudando Agora")} (${studyingMembers.length})',
                    style: TextStyle(
                      color: context.appTextPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 220,
                childAspectRatio: 0.82,
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
              ),
              delegate: SliverChildBuilderDelegate(
                (context, index) => _buildMemberCard(studyingMembers[index], t),
                childCount: studyingMembers.length,
              ),
            ),
          ),
        ],
        if (restingMembers.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 12),
              child: Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: context.appTextMuted,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${t.tr("resting_inactive", fallback: "Descansando / Inativos")} (${restingMembers.length})',
                    style: TextStyle(
                      color: context.appTextSecondary,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 220,
                childAspectRatio: 0.82,
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
              ),
              delegate: SliverChildBuilderDelegate(
                (context, index) => _buildMemberCard(restingMembers[index], t),
                childCount: restingMembers.length,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildMemberCard(GroupMemberModel member, AppTranslation t) {
    // The member list is polled every 30 seconds, so right after stopping the
    // timer the server row can still read "studying" and keep counting. On your
    // own card the local timer is the authority, which flips the status and
    // stops the counter immediately.
    final currentUserId = ref.watch(authStateProvider).user?.id;
    final timerState = ref.watch(timerNotifierProvider);
    final isMe = currentUserId != null && member.userId == currentUserId;

    final isStudying = isMe ? timerState.isRunning : member.isStudying;
    final isPaused = isMe ? timerState.isPaused : member.isPaused;
    final sessionStartedAt =
        isMe ? timerState.sessionStartAt : member.sessionStartedAt;

    final isActivelyStudying = isStudying && !isPaused;
    final StudiconPose pose;
    if (isActivelyStudying) {
      pose =
          member.studyMs > 7200000 ? StudiconPose.ignite1 : StudiconPose.sweat1;
    } else if (isPaused) {
      pose = StudiconPose.smoke1;
    } else {
      pose = StudiconPose.normal1;
    }

    return InkWell(
      key: ValueKey('group-member-${member.userId}'),
      borderRadius: BorderRadius.circular(12),
      onTap: () =>
          MemberSheet.show(context, groupId: widget.group.id, member: member),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: context.palette.card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isActivelyStudying
                ? context.palette.primary.withValues(alpha: 0.6)
                : context.palette.border,
            width: isActivelyStudying ? 2 : 1,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              children: [
                member.hasCustomAvatar
                    ? CircleAvatar(
                        radius: 28,
                        backgroundColor: context.appSurface,
                        backgroundImage: ResizeImage(
                            NetworkImage(member.avatarUrl),
                            width: 128,
                            height: 128),
                      )
                    : StudiconAvatar(
                        studiconId: member.studiconId,
                        pose: pose,
                        size: 56,
                      ),
                if (isActivelyStudying)
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        color: AppColors.success,
                        shape: BoxShape.circle,
                        border: Border.all(color: context.appCard, width: 2),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              member.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: context.appTextPrimary,
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 4),
            if (isActivelyStudying)
              // Ticks locally from the session start once per second, without any
              // request, so the row no longer freezes between the 30-second polls.
              // The accumulated total is the base, so a new session continues the
              // day's study time instead of restarting at zero. Falls back to the
              // static label when the API sent no usable start.
              MemberLiveTimer(
                isStudying: isStudying,
                isPaused: isPaused,
                sessionStartedAt: sessionStartedAt,
                baseMs: member.studyMs,
                activePrefix: t.tr("studying", fallback: "Estudando"),
                staticLabel:
                    '${t.tr("studying", fallback: "Estudando")} (${_formatMs(member.studyMs)})',
                style: TextStyle(
                  fontSize: 12,
                  color: context.appPrimary,
                ),
              )
            else
              Text(
                isPaused
                    ? '${t.tr("paused", fallback: "Pausado")} (${_formatMs(member.studyMs)})'
                    : '${t.tr("resting", fallback: "Resting")} (${_formatMs(member.studyMs)})',
                style: TextStyle(
                  fontSize: 12,
                  color: isPaused ? AppColors.warning : context.appTextMuted,
                ),
              ),
            if (!isActivelyStudying) ...[
              const SizedBox(height: 8),
              InkWell(
                onTap: () => _shakeUser(member),
                borderRadius: BorderRadius.circular(6),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: context.appPrimary.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '🔔 ${t.tr("shake", fallback: "Shake")}',
                    style: TextStyle(
                      color: context.appPrimary,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
