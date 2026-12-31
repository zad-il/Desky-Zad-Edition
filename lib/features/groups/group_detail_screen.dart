import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/network/app_freshness_coordinator.dart';
import '../../core/network/connection_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/localization/app_translation.dart';
import '../../data/models/group_model.dart';
import '../../data/models/group_member_model.dart';
import '../../data/repositories/group_repository.dart';
import 'lifecycle_poll_coordinator.dart';
import 'widgets/member_live_timer.dart';
import 'widgets/member_sheet.dart';
import '../../shared/widgets/offline_section_view.dart';
import '../../shared/widgets/studicon_avatar.dart';
import '../../core/cdn/cdn_resolver.dart';
import '../../core/utils/study_day_helper.dart';
import '../auth/auth_notifier.dart';
import '../settings/settings_notifier.dart';
import '../timer/offline_sync_notifier.dart';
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
  bool _membersRefreshFailed = false;
  bool _ranksRefreshFailed = false;
  int _pollTickCount = 0;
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
                fallback: 'Joined group successfully!')),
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
                fallback: 'Could not join the group.')),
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
        title: Text(t.tr('leave_group', fallback: 'Leave Group'),
            style: TextStyle(color: context.appTextPrimary)),
        content: Text(
          t.tr('leave_group_confirm',
              fallback: 'Are you sure you want to leave this group?'),
          style: TextStyle(color: context.appTextSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(t.tr('cancel', fallback: 'Cancel'),
                style: TextStyle(color: context.appTextMuted)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            child: Text(t.tr('leave', fallback: 'Leave')),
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
                    fallback: 'You left the group.'))),
          );
        }
      }
    }
  }

  /// Starts the member poll timer (every 30 s, ranks every 60 s), replacing
  /// any previous timer so a resume cannot stack timers.
  void _startPollTimers() {
    _refreshTimer?.cancel();
    if (!mounted || !ref.read(connectionControllerProvider).isOnline) return;
    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted || !ref.read(connectionControllerProvider).isOnline) {
        _stopPollTimers();
        return;
      }
      _pollTickCount++;
      _loadMembersSilently();
      if (_pollTickCount % 2 == 0) {
        _loadGroupRanksSilently();
      }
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
        if (!mounted || !ref.read(connectionControllerProvider).isOnline) return;
        _loadMembersSilently();
        _loadGroupRanksSilently();
        _startPollTimers();
      },
      onBackground: _stopPollTimers,
    )..attach();
    if (ref.read(connectionControllerProvider).isOnline) {
      _loadGroupData();
      _startPollTimers();
    } else {
      _isLoadingMembers = false;
    }
  }

  @override
  void dispose() {
    _pollCoordinator.detach();
    _stopPollTimers();
    _tabController.dispose();
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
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
    if (!mounted || !ref.read(connectionControllerProvider).isOnline) return;
    setState(() => _isLoadingRanks = true);
    try {
      final repo = ref.read(groupRepositoryProvider);
      final settings = ref.read(settingsNotifierProvider);
      final result = await repo.fetchGroupRanksResult(
        widget.group.id,
        period: _selectedGroupRankPeriod,
        countryId: settings.selectedCountry.id,
        gmtOffset: StudyDayHelper.gmtOffsetFor(settings.selectedCountry),
        resetHour: settings.dayResetHour,
      );
      if (!mounted) return;
      if (result.succeeded) {
        setState(() {
          _groupRanks = result.items;
          _ranksRefreshFailed = false;
          _isLoadingRanks = false;
        });
      } else {
        setState(() {
          _ranksRefreshFailed = true;
          _isLoadingRanks = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _ranksRefreshFailed = true;
          _isLoadingRanks = false;
        });
      }
    }
  }

  Future<void> _loadMembersSilently() async {
    if (!mounted || !ref.read(connectionControllerProvider).isOnline) return;
    try {
      final repo = ref.read(groupRepositoryProvider);
      final settings = ref.read(settingsNotifierProvider);
      final result = await repo.fetchMembersResult(
        widget.group.id,
        countryId: settings.selectedCountry.id,
      );
      if (!mounted) return;
      if (result.succeeded) {
        setState(() {
          _members = result.items;
          _membersRefreshFailed = false;
        });
      } else {
        setState(() => _membersRefreshFailed = true);
      }
    } catch (_) {
      if (mounted) setState(() => _membersRefreshFailed = true);
    }
  }

  Widget _buildRefreshErrorChip(VoidCallback onRetry) {
    return Container(
      margin: const EdgeInsets.fromLTRB(24, 12, 24, 0),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Icon(Icons.sync_problem_rounded,
              size: 16, color: context.appTextPrimary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              "Couldn't refresh",
              style: TextStyle(
                color: context.appTextPrimary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          TextButton(
            onPressed: onRetry,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: const Size(0, 28),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              'Retry',
              style: TextStyle(
                color: context.appPrimary,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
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
            ? '${t.tr("shake_sent_to", fallback: "Nudge sent to")} ${member.name}!'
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
    ref.listen<ConnectionStatus>(
      connectionControllerProvider.select((s) => s.status),
      (previous, next) {
        if (next != ConnectionStatus.online) {
          _stopPollTimers();
        } else if (previous != ConnectionStatus.online &&
            next == ConnectionStatus.online &&
            mounted) {
          _loadGroupData();
          _startPollTimers();
        }
      },
    );

    // Refresh members + ranks right after /study/stop or offline sync commits
    // on the server (avoiding racing ahead of the in-flight stop request).
    ref.listen<DateTime?>(
      timerNotifierProvider.select((state) => state.lastServerSyncAt),
      (previous, next) {
        if (next != null && next != previous && mounted) {
          _loadMembersSilently();
          _loadGroupRanksSilently();
        }
      },
    );
    ref.listen<DateTime?>(
      offlineSyncNotifierProvider.select((state) => state.lastSuccessfulSyncAt),
      (previous, next) {
        if (next != null && next != previous && mounted) {
          _loadMembersSilently();
          _loadGroupRanksSilently();
        }
      },
    );
    ref.listen<int>(appFreshnessTickProvider, (previous, next) {
      if (next != previous &&
          mounted &&
          ref.read(connectionControllerProvider).isOnline) {
        _loadMembersSilently();
        _loadGroupRanksSilently();
      }
    });
    ref.listen<(int, double?, int)>(
      settingsNotifierProvider.select(
        (s) => (
          s.selectedCountry.id,
          s.selectedCountry.gmtOffset,
          s.dayResetHour,
        ),
      ),
      (previous, next) {
        if (next != previous &&
            mounted &&
            ref.read(connectionControllerProvider).isOnline) {
          _loadMembersSilently();
          _loadGroupRanksSilently();
        }
      },
    );

    final connStatus =
        ref.watch(connectionControllerProvider.select((s) => s.status));
    if (connStatus != ConnectionStatus.online) {
      return Scaffold(
        backgroundColor: context.palette.background,
        appBar: AppBar(
          title: Text(widget.group.name,
              style: AppTextStyles.titleLarge
                  .copyWith(color: context.appTextPrimary)),
        ),
        body: const OfflineSectionView(sectionName: 'Group details'),
      );
    }

    // The server row lags behind the local timer by up to one poll interval, so
    // the current user's own row is resolved locally here too: otherwise their
    // card sits in the "studying" section while the card itself says resting.
    // Watch only running/paused status so the entire 2-tab screen does not
    // rebuild every second while the local timer ticks.
    final localTimerStatus = ref.watch(
      timerNotifierProvider.select((s) => (isRunning: s.isRunning, isPaused: s.isPaused)),
    );
    final activeUser = ref.watch(authStateProvider).user;
    final studyingMembers = _members.where((m) {
      final isMe = activeUser != null && m.userId == activeUser.id;
      final isStudying = isMe ? localTimerStatus.isRunning : m.isStudying;
      final isPaused = isMe ? localTimerStatus.isPaused : m.isPaused;
      return isStudying && !isPaused;
    }).toList();
    final todayTotalMs = _members.fold<int>(0, (sum, m) => sum + m.studyMs);
    final t = ref.watch(appTranslationProvider);
    final palette = context.palette;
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
              '${studyingMembers.length} ${t.tr("studying_now", fallback: "studying now")} • ${t.tr("today_total", fallback: "Today Total")}: ${_formatMs(todayTotalMs)} • ${t.tr("goal", fallback: "Goal")}: ${widget.group.dailyGoalHours}h/${t.tr("day", fallback: "day")}',
              style: TextStyle(fontSize: 12, color: context.appTextSecondary),
            ),
          ],
        ),
        actions: [
          if (isMember)
            IconButton(
              icon: const Icon(Icons.exit_to_app, color: AppColors.error),
              tooltip: t.tr('leave_group', fallback: 'Leave Group'),
              onPressed: _leaveGroup,
            )
          else
            TextButton.icon(
              icon: Icon(Icons.group_add, color: context.appPrimary),
              label: Text(t.tr('join', fallback: 'Join'),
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
            Tab(text: t.tr('studying_now', fallback: 'Studying Now')),
            Tab(text: t.tr('group_ranking', fallback: 'Group Ranking')),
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
                  width: double.infinity,
                  padding: EdgeInsets.symmetric(
                    horizontal:
                        MediaQuery.sizeOf(context).width < 520 ? 12 : 24,
                    vertical: 12,
                  ),
                  color: palette.surface,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ChoiceChip(
                            label: Text(t.tr('today', fallback: 'Today')),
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
                          ChoiceChip(
                            label:
                                Text(t.tr('this_week', fallback: 'This Week')),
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
                          ChoiceChip(
                            label: Text(
                                t.tr('this_month', fallback: 'This Month')),
                            selected: _selectedGroupRankPeriod == 'month',
                            selectedColor: palette.primary,
                            backgroundColor: palette.card,
                            labelStyle: TextStyle(
                                color: _selectedGroupRankPeriod == 'month'
                                    ? Theme.of(context).colorScheme.onPrimary
                                    : context.appTextMuted),
                            onSelected: (_) {
                              setState(
                                  () => _selectedGroupRankPeriod = 'month');
                              _loadGroupRanksSilently();
                            },
                          ),
                        ],
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _selectedGroupRankPeriod == 'day'
                                ? t.tr('today_total', fallback: 'Today Total')
                                : _selectedGroupRankPeriod == 'week'
                                    ? t.tr('weekly_total',
                                        fallback: 'Weekly Total')
                                    : t.tr('monthly_total',
                                        fallback: 'Monthly Total'),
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
                    ],
                  ),
                ),
                if (_ranksRefreshFailed && displayList.isNotEmpty)
                  _buildRefreshErrorChip(_loadGroupRanksSilently),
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
                                        'No records found for this period.'),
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
                                          StudiconAvatar(
                                            studiconId: member.studiconId,
                                            customAvatarUrl:
                                                member.hasCustomAvatar
                                                    ? member.avatarUrl
                                                    : null,
                                            pose: CdnResolver.resolvePose(
                                              isStudying: member.isStudying,
                                              isPaused: member.isPaused,
                                              studyMs: member.studyMs,
                                            ),
                                            isStudying: member.isStudying &&
                                                !member.isPaused,
                                            size: 40,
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

  Widget _buildMembersGridTab(AppTranslation t) {
    final currentUserId = ref.watch(authStateProvider.select((s) => s.user?.id));
    final localTimer = ref.watch(
      timerNotifierProvider.select(
        (s) => (
          isRunning: s.isRunning,
          isPaused: s.isPaused,
          todayTotalMinutes: s.todayTotalMs ~/ 60000,
          currentSubjectId: s.currentSubject?.id,
        ),
      ),
    );
    final now = DateTime.now();
    bool isMeMember(GroupMemberModel m) =>
        currentUserId != null && m.userId == currentUserId;
    bool rowIsStudying(GroupMemberModel m) =>
        isMeMember(m) ? localTimer.isRunning : m.isStudying;
    bool rowIsPaused(GroupMemberModel m) =>
        isMeMember(m) ? localTimer.isPaused : m.isPaused;
    int effectiveMs(GroupMemberModel m) => isMeMember(m)
        ? localTimer.todayTotalMinutes * 60000
        : m.effectiveStudyMs(now);

    final studyingMembers =
        _members.where((m) => rowIsStudying(m) && !rowIsPaused(m)).toList()
          ..sort((a, b) {
            final cmp = effectiveMs(b).compareTo(effectiveMs(a));
            if (cmp != 0) return cmp;
            return a.name.toLowerCase().compareTo(b.name.toLowerCase());
          });

    final restingMembers =
        _members.where((m) => !rowIsStudying(m) || rowIsPaused(m)).toList()
          ..sort((a, b) {
            final cmp = effectiveMs(b).compareTo(effectiveMs(a));
            if (cmp != 0) return cmp;
            return a.name.toLowerCase().compareTo(b.name.toLowerCase());
          });

    if (_members.isEmpty) {
      return Center(
        child: Text(
          t.tr('no_group_members', fallback: 'No members in this group yet.'),
          style: TextStyle(color: context.appTextMuted),
        ),
      );
    }

    return CustomScrollView(
      slivers: [
        if (_membersRefreshFailed)
          SliverToBoxAdapter(
            child: _buildRefreshErrorChip(_loadMembersSilently),
          ),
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
                    '${t.tr("studying_now", fallback: "Studying Now")} (${studyingMembers.length})',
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
                    '${t.tr("resting_inactive", fallback: "Resting / Inactive")} (${restingMembers.length})',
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
    final isMe = currentUserId != null && member.userId == currentUserId;
    final localTimer = isMe
        ? ref.watch(
            timerNotifierProvider.select(
              (s) => (
                isRunning: s.isRunning,
                isPaused: s.isPaused,
                sessionStartAt: s.sessionStartAt,
                todayTotalMs: s.todayTotalMs,
                dailyGoalMinutes: s.dailyGoalMinutes,
              ),
            ),
          )
        : null;

    final isStudying = isMe ? localTimer!.isRunning : member.isStudying;
    final isPaused = isMe ? localTimer!.isPaused : member.isPaused;
    final sessionStartedAt =
        isMe ? localTimer!.sessionStartAt : member.sessionStartedAt;

    final isActivelyStudying = isStudying && !isPaused;
    final now = DateTime.now();
    final effectiveTotalMs = isMe
        ? localTimer!.todayTotalMs
        : member.effectiveStudyMs(now);
    final currentSegmentMs = isMe && localTimer!.sessionStartAt != null
        ? math.max(0, now.difference(localTimer.sessionStartAt!).inMilliseconds)
        : 0;
    final displayBaseMs = isMe
        ? math.max(0, localTimer!.todayTotalMs - currentSegmentMs)
        : member.studyMs;
    final pose = CdnResolver.resolvePose(
      isStudying: isStudying,
      isPaused: isPaused,
      studyMs: effectiveTotalMs,
      dailyGoalMs: isMe ? localTimer!.dailyGoalMinutes * 60000 : 0,
    );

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
                StudiconAvatar(
                  studiconId: member.studiconId,
                  customAvatarUrl:
                      member.hasCustomAvatar ? member.avatarUrl : null,
                  pose: pose,
                  isStudying: isActivelyStudying,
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
                baseMs: displayBaseMs,
                activePrefix: t.tr("studying", fallback: "Studying"),
                staticLabel:
                    '${t.tr("studying", fallback: "Studying")} (${_formatMs(effectiveTotalMs)})',
                style: TextStyle(
                  fontSize: 12,
                  color: context.appPrimary,
                ),
              )
            else
              Text(
                isPaused
                    ? '${t.tr("paused", fallback: "Paused")} (${_formatMs(effectiveTotalMs)})'
                    : '${t.tr("resting", fallback: "Resting")} (${_formatMs(effectiveTotalMs)})',
                style: TextStyle(
                  fontSize: 12,
                  color: isPaused ? AppColors.warning : context.appTextMuted,
                ),
              ),
            if (!isActivelyStudying && !isMe) ...[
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
