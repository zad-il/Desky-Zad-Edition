import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/cdn/cdn_resolver.dart';
import '../../../core/localization/app_translation.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/color_utils.dart';
import '../../../core/utils/study_day_helper.dart';
import '../../../data/models/group_member_model.dart';
import '../../../shared/widgets/studicon_avatar.dart';
import '../../auth/auth_notifier.dart';
import '../../settings/settings_notifier.dart';
import '../../timer/timer_notifier.dart';
import '../group_detail_screen.dart' show groupRepositoryProvider;
import 'member_live_timer.dart';

/// What a click on a group member opens: who they are, what they are doing,
/// today's and this week's time with their weekly rank, and a Nudge button.
class MemberSheet extends ConsumerStatefulWidget {
  const MemberSheet({super.key, required this.groupId, required this.member});

  final int groupId;
  final GroupMemberModel member;

  static Future<void> show(BuildContext context, {required int groupId, required GroupMemberModel member}) {
    return showDialog(
      context: context,
      builder: (_) => MemberSheet(groupId: groupId, member: member),
    );
  }

  @override
  ConsumerState<MemberSheet> createState() => _MemberSheetState();
}

class _MemberSheetState extends ConsumerState<MemberSheet> {
  late final Future<(int, int)?> _weekly = _loadWeekly();
  bool _sending = false;
  bool? _sent;

  /// (rank, weekly ms) of this member, or null when the ranking has no row.
  Future<(int, int)?> _loadWeekly() async {
    try {
      final settings = ref.read(settingsNotifierProvider);
      final ranks = await ref.read(groupRepositoryProvider).fetchWeeklyRanks(
            widget.groupId,
            countryId: settings.selectedCountry.id,
            gmtOffset: StudyDayHelper.gmtOffsetFor(settings.selectedCountry),
            resetHour: settings.dayResetHour,
          );
      final i = ranks.indexWhere((m) => m.userId == widget.member.userId);
      return i < 0 ? null : (i + 1, ranks[i].studyMs);
    } catch (_) {
      return null;
    }
  }

  Future<void> _nudge() async {
    setState(() => _sending = true);
    final ok = await ref
        .read(groupRepositoryProvider)
        .shakeMember(
          groupId: widget.groupId,
          targetUserId: widget.member.userId,
          from: ref.read(authStateProvider).user?.name ?? '',
        );
    if (mounted) {
      setState(() {
        _sending = false;
        _sent = ok;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(appTranslationProvider);
    final palette = context.palette;
    final m = widget.member;
    final me = ref.watch(authStateProvider.select((s) => s.user?.id)) == m.userId;
    final localTimer = me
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
    final isStudying = me ? localTimer!.isRunning : m.isStudying;
    final isPaused = me ? localTimer!.isPaused : m.isPaused;
    final sessionStartedAt =
        me ? localTimer!.sessionStartAt : m.sessionStartedAt;
    final active = isStudying && !isPaused;
    final now = DateTime.now();
    final effectiveStudyMs =
        me ? localTimer!.todayTotalMs : m.effectiveStudyMs(now);
    final currentSegmentMs = me && localTimer!.sessionStartAt != null
        ? math.max(0, now.difference(localTimer.sessionStartAt!).inMilliseconds)
        : 0;
    final todayBaseMs = me
        ? math.max(0, localTimer!.todayTotalMs - currentSegmentMs)
        : m.studyMs;
    final dailyGoalMs = me ? localTimer!.dailyGoalMinutes * 60000 : 0;
    final status = active
        ? t.tr('studying', fallback: 'Studying')
        : isPaused
            ? t.tr('paused', fallback: 'Paused')
            : t.tr('resting', fallback: 'Resting');
    final statusColor = active
        ? palette.primary
        : (isPaused ? AppColors.warning : palette.textMuted);
    final nudgeBg = AppColors.warning;
    final nudgeFg =
        ThemeData.estimateBrightnessForColor(nudgeBg) == Brightness.dark
            ? Colors.white
            : const Color(0xFF14121B);

    Widget stat(String label, Widget value) => Expanded(
          child: Column(
            children: [
              Text(label, style: TextStyle(fontSize: 12, color: palette.textMuted)),
              const SizedBox(height: 4),
              DefaultTextStyle(
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: palette.textPrimary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
                child: value,
              ),
            ],
          ),
        );

    return Dialog(
      backgroundColor: palette.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              StudiconAvatar(
                studiconId: m.studiconId,
                customAvatarUrl: m.hasCustomAvatar ? m.avatarUrl : null,
                pose: CdnResolver.resolvePose(
                  isStudying: isStudying,
                  isPaused: isPaused,
                  studyMs: effectiveStudyMs,
                  dailyGoalMs: dailyGoalMs,
                ),
                size: 96,
                isStudying: active,
              ),
              const SizedBox(height: 10),
              Text(m.name,
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: palette.textPrimary)),
              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(color: statusColor, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 6),
                  Text(status, style: TextStyle(fontSize: 13, color: statusColor)),
                  if (active && (m.currentSubject ?? '').isNotEmpty) ...[
                    Text('  ·  ', style: TextStyle(color: palette.textMuted)),
                    if (m.subjectColor != null)
                      Container(
                        width: 3,
                        height: 12,
                        color: ColorUtils.fromArgbInt(m.subjectColor!),
                      ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        m.currentSubject!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, color: palette.textSecondary),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  stat(
                    t.tr('classic_today', fallback: 'Today'),
                    active && sessionStartedAt != null
                        ? MemberLiveTimer(
                            isStudying: isStudying,
                            isPaused: isPaused,
                            sessionStartedAt: sessionStartedAt,
                            baseMs: todayBaseMs,
                            activePrefix: '',
                            staticLabel: formatElapsed(
                              Duration(milliseconds: effectiveStudyMs),
                            ),
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: palette.textPrimary,
                            ),
                          )
                        : Text(
                            formatElapsed(
                              Duration(milliseconds: effectiveStudyMs),
                            ),
                          ),
                  ),
                  stat(
                    t.tr('classic_current_session', fallback: 'Current session'),
                    active
                        ? MemberLiveTimer(
                            isStudying: isStudying,
                            isPaused: isPaused,
                            sessionStartedAt: sessionStartedAt,
                            activePrefix: '',
                            staticLabel: '—',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: palette.textPrimary,
                            ),
                          )
                        : const Text('—'),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              FutureBuilder<(int, int)?>(
                future: _weekly,
                builder: (context, snap) {
                  final v = snap.data;
                  final loading = snap.connectionState != ConnectionState.done;
                  return Row(
                    children: [
                      stat(t.tr('classic_this_week', fallback: 'This week'),
                          Text(loading ? '…' : (v == null ? '—' : formatElapsed(Duration(milliseconds: v.$2))))),
                      stat(t.tr('classic_weekly_rank', fallback: 'Weekly rank'),
                          Text(loading ? '…' : (v == null ? '—' : '#${v.$1}'))),
                    ],
                  );
                },
              ),
              const SizedBox(height: 20),
              if (!me)
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    key: const ValueKey('member-nudge'),
                    style: FilledButton.styleFrom(
                      backgroundColor: nudgeBg,
                      foregroundColor: nudgeFg,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    onPressed: _sending || _sent == true ? null : _nudge,
                    icon: const Icon(Icons.notifications_active_outlined, size: 18),
                    label: Text(
                      _sent == true
                          ? t.tr('classic_nudge_sent', fallback: 'Nudge sent')
                          : t.tr('shake', fallback: 'Nudge'),
                    ),
                  ),
                ),
              if (_sent == false)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                      t.tr('shake_failed', fallback: 'Could not send the nudge.'),
                      style: const TextStyle(fontSize: 12, color: AppColors.error)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
