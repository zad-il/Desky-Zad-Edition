import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/network/app_freshness_coordinator.dart';
import '../../core/network/connection_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/study_day_helper.dart';
import '../../data/repositories/rank_repository.dart';
import '../../shared/widgets/offline_section_view.dart';
import '../auth/auth_notifier.dart';
import '../settings/settings_notifier.dart';
import '../timer/offline_sync_notifier.dart';
import '../timer/timer_notifier.dart';
import 'widgets/study_calendar.dart';

final rankRepositoryProvider = Provider<RankRepository>((ref) {
  return RankRepository();
});

class RanksScreen extends ConsumerStatefulWidget {
  const RanksScreen({super.key});

  @override
  ConsumerState<RanksScreen> createState() => _RanksScreenState();
}

class _RanksScreenState extends ConsumerState<RanksScreen> {
  static const int _maxCachedQuarters = 6;

  late DateTime _calendarMonth;
  late String _lastEffectiveStudyDate;
  Map<String, int> _calendarStudyMs = {};
  final Map<String, Map<String, int>> _quarterCache = {};
  bool _isLoadingCalendar = true;
  bool _refreshFailed = false;
  int _calendarRequest = 0;

  @override
  void dispose() {
    _quarterCache.clear();
    super.dispose();
  }

  DateTime _effectiveToday() {
    final settings = ref.read(settingsNotifierProvider);
    final ymd = StudyDayHelper.todayYmd(
      gmtOffset: StudyDayHelper.gmtOffsetFor(settings.selectedCountry),
      resetHour: settings.dayResetHour,
    );
    return DateTime.parse(ymd);
  }

  @override
  void initState() {
    super.initState();
    final today = _effectiveToday();
    _calendarMonth = DateTime(today.year, today.month);
    _lastEffectiveStudyDate = StudyDayHelper.formatYmd(today);
    if (ref.read(connectionControllerProvider).isOnline) {
      _loadCalendarMonth();
    } else {
      _isLoadingCalendar = false;
    }
  }

  ({String key, String startDate, String endDate}) _quarterInfo(
    int userId,
    DateTime month,
  ) {
    final firstQuarterMonth = ((month.month - 1) ~/ 3) * 3 + 1;
    final firstDay = DateTime(month.year, firstQuarterMonth, 1);
    final lastDay = DateTime(month.year, firstQuarterMonth + 3, 0);
    final startDate = DateFormat('yyyy-MM-dd').format(firstDay);
    final endDate = DateFormat('yyyy-MM-dd').format(lastDay);
    return (
      key: '${userId}_${startDate}_$endDate',
      startDate: startDate,
      endDate: endDate,
    );
  }

  bool _isCurrentQuarter(DateTime month) {
    final now = _effectiveToday();
    final currentQ = ((now.month - 1) ~/ 3);
    final shownQ = ((month.month - 1) ~/ 3);
    return now.year == month.year && currentQ == shownQ;
  }

  Future<void> _loadCalendarMonth({
    bool forceRefresh = false,
    bool silent = false,
  }) async {
    final user = ref.read(authStateProvider).user;
    if (user == null) {
      if (mounted) setState(() => _isLoadingCalendar = false);
      return;
    }
    final info = _quarterInfo(user.id, _calendarMonth);

    if (!forceRefresh && _quarterCache.containsKey(info.key)) {
      setState(() {
        _calendarStudyMs = _quarterCache[info.key]!;
        _refreshFailed = false;
        _isLoadingCalendar = false;
      });
      return;
    }

    if (!ref.read(connectionControllerProvider).isOnline) {
      if (mounted) setState(() => _isLoadingCalendar = false);
      return;
    }

    final request = ++_calendarRequest;
    if (!silent) {
      setState(() => _isLoadingCalendar = true);
    }

    final repo = ref.read(rankRepositoryProvider);
    try {
      final result = await repo.fetchDailyStudyMsResult(
        userId: user.id,
        startDate: info.startDate,
        endDate: info.endDate,
      );
      if (!mounted || request != _calendarRequest) return;
      if (result.succeeded) {
        if (!_quarterCache.containsKey(info.key) &&
            _quarterCache.length >= _maxCachedQuarters) {
          _quarterCache.remove(_quarterCache.keys.first);
        }
        _quarterCache[info.key] = result.data;
        setState(() {
          _calendarStudyMs = result.data;
          _refreshFailed = false;
        });
      } else {
        setState(() => _refreshFailed = true);
      }
    } catch (_) {
      if (mounted && request == _calendarRequest) {
        setState(() => _refreshFailed = true);
      }
    } finally {
      if (mounted && request == _calendarRequest) {
        setState(() => _isLoadingCalendar = false);
      }
    }
  }

  void _refreshCurrentQuarterSilently() {
    if (!mounted || !ref.read(connectionControllerProvider).isOnline) return;
    if (!_isCurrentQuarter(_calendarMonth)) return;
    final user = ref.read(authStateProvider).user;
    if (user == null) return;
    final info = _quarterInfo(user.id, _calendarMonth);
    _quarterCache.remove(info.key);
    _loadCalendarMonth(forceRefresh: true, silent: true);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<ConnectionStatus>(
      connectionControllerProvider.select((s) => s.status),
      (prev, next) {
        if (prev != ConnectionStatus.online &&
            next == ConnectionStatus.online) {
          _loadCalendarMonth(forceRefresh: _isCurrentQuarter(_calendarMonth));
        }
      },
    );
    ref.listen<DateTime?>(
      timerNotifierProvider.select((s) => s.lastServerSyncAt),
      (prev, next) {
        if (next != null && next != prev) {
          _refreshCurrentQuarterSilently();
        }
      },
    );
    ref.listen<DateTime?>(
      offlineSyncNotifierProvider.select((s) => s.lastSuccessfulSyncAt),
      (prev, next) {
        if (next != null && next != prev) {
          _refreshCurrentQuarterSilently();
        }
      },
    );
    ref.listen<int>(appFreshnessTickProvider, (prev, next) {
      if (next != prev) {
        _refreshCurrentQuarterSilently();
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
      (prev, next) {
        if (next == prev) return;
        final today = _effectiveToday();
        final ymd = StudyDayHelper.formatYmd(today);
        if (ymd != _lastEffectiveStudyDate) {
          _lastEffectiveStudyDate = ymd;
          setState(() => _calendarMonth = DateTime(today.year, today.month));
          _refreshCurrentQuarterSilently();
        }
      },
    );
    ref.listen<String>(
      timerNotifierProvider.select((s) => s.lastStudyDate),
      (prev, next) {
        if (next.isEmpty || next == prev || next == _lastEffectiveStudyDate) {
          return;
        }
        if (ref.read(authStateProvider).user == null ||
            !ref.read(connectionControllerProvider).isOnline) {
          return;
        }
        final rolled = DateTime.tryParse(next);
        if (rolled == null) return;
        _lastEffectiveStudyDate = next;
        final currentShown = _calendarMonth;
        final wasShowingOldToday =
            prev != null && prev.startsWith('${currentShown.year}-${currentShown.month.toString().padLeft(2, '0')}');
        if (wasShowingOldToday &&
            (rolled.year != currentShown.year ||
                rolled.month != currentShown.month)) {
          setState(() => _calendarMonth = DateTime(rolled.year, rolled.month));
        }
        _refreshCurrentQuarterSilently();
      },
    );

    final connStatus =
        ref.watch(connectionControllerProvider.select((s) => s.status));
    final palette = context.palette;

    if (connStatus != ConnectionStatus.online) {
      return Scaffold(
        backgroundColor: palette.background,
        body: const OfflineSectionView(sectionName: 'Calendar'),
      );
    }

    return Scaffold(
      backgroundColor: palette.background,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Container(
          decoration: BoxDecoration(
            color: context.appSurface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: context.appBorder),
          ),
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_refreshFailed && _calendarStudyMs.isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.warning.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: AppColors.warning.withValues(alpha: 0.5),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.sync_problem_rounded,
                        size: 16,
                        color: context.appTextPrimary,
                      ),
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
                        onPressed: () => _loadCalendarMonth(forceRefresh: true),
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
                ),
              StudyCalendar(
                dailyStudyTimeMs: _calendarStudyMs,
                month: _calendarMonth,
                isLoading: _isLoadingCalendar,
                onMonthChanged: (month) {
                  setState(() => _calendarMonth = month);
                  _loadCalendarMonth();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
