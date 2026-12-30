import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/localization/app_translation.dart';
import '../../data/models/group_model.dart';
import '../auth/auth_notifier.dart';
import 'group_order.dart';
import 'group_detail_screen.dart';

class GroupsScreen extends ConsumerStatefulWidget {
  const GroupsScreen({super.key});

  @override
  ConsumerState<GroupsScreen> createState() => _GroupsScreenState();
}

class _GroupsScreenState extends ConsumerState<GroupsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(authStateProvider.notifier).refreshUserGroups();
    });
  }

  Widget _buildGroupCard(GroupModel group, AppTranslation t) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Container(
        decoration: BoxDecoration(
          color: context.palette.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: context.palette.border),
        ),
        padding: const EdgeInsets.all(16),
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: context.palette.primary.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.group_work_rounded,
              color: context.palette.primary,
            ),
          ),
          title: Row(
            children: [
              Expanded(
                child: Text(
                  group.name,
                  style: TextStyle(
                    color: context.appTextPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (group.isPrivate) ...[
                const SizedBox(width: 6),
                const Icon(Icons.lock_rounded,
                    size: 16, color: AppColors.warning),
              ],
            ],
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${group.category} • ${group.membersCount}/${group.maxCapacity} ${t.tr("members_lower", fallback: "members")} • ${t.tr("goal", fallback: "Goal")}: ${group.dailyGoalHours}h/${t.tr("today", fallback: "day")}',
                  style: TextStyle(
                    color: context.appTextSecondary,
                    fontSize: 13,
                  ),
                ),
                if (group.notice != null &&
                    group.notice!.trim().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    group.notice!.trim(),
                    style: TextStyle(
                      color: context.appTextMuted,
                      fontSize: 12,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
          trailing: ElevatedButton(
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => GroupDetailScreen(group: group),
                ),
              );
              if (mounted) {
                ref.read(authStateProvider.notifier).refreshUserGroups();
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: context.appSurface,
              foregroundColor: context.appTextPrimary,
              side: BorderSide(color: context.appBorder),
            ),
            child: Text(t.tr('open', fallback: 'Open')),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final myGroups = ref.watch(orderedMyGroupsProvider);
    final t = ref.watch(appTranslationProvider);
    final palette = context.palette;

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        title: Text(
          t.tr('my_groups', fallback: 'My Groups'),
          style:
              AppTextStyles.titleLarge.copyWith(color: context.appTextPrimary),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: t.tr('refresh', fallback: 'Refresh'),
            onPressed: () {
              ref.read(authStateProvider.notifier).refreshUserGroups();
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: myGroups.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.group_off_rounded,
                        size: 48, color: context.appTextMuted),
                    const SizedBox(height: 12),
                    Text(
                      t.tr('no_groups',
                          fallback:
                              'You are not participating in any study groups right now.'),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: context.appTextSecondary),
                    ),
                  ],
                ),
              ),
            )
          : RefreshIndicator(
              onRefresh: () async {
                await ref.read(authStateProvider.notifier).refreshUserGroups();
              },
              // Drag a group to rearrange the list (saved on this device;
              // the timer's group panel follows the same order).
              child: ReorderableListView.builder(
                key: const ValueKey('my-groups-list'),
                padding: const EdgeInsets.all(24),
                itemCount: myGroups.length,
                buildDefaultDragHandles: false,
                proxyDecorator: (child, _, __) => Material(
                    color: Colors.transparent, elevation: 8, child: child),
                onReorder: (from, to) => ref
                    .read(groupOrderProvider.notifier)
                    .move(myGroups, from, to),
                itemBuilder: (context, index) {
                  final group = myGroups[index];
                  return ReorderableDelayedDragStartListener(
                    key: ValueKey('my-group-${group.id}'),
                    index: index,
                    child: Row(
                      children: [
                        ReorderableDragStartListener(
                          index: index,
                          child: MouseRegion(
                            cursor: SystemMouseCursors.grab,
                            child: Padding(
                              padding:
                                  const EdgeInsets.only(right: 8, bottom: 12),
                              child: Icon(Icons.drag_indicator_rounded,
                                  color: palette.textMuted),
                            ),
                          ),
                        ),
                        Expanded(child: _buildGroupCard(group, t)),
                      ],
                    ),
                  );
                },
              ),
            ),
    );
  }
}
