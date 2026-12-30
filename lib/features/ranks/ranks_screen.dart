import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/localization/app_translation.dart';
import '../../data/repositories/rank_repository.dart';
import '../auth/auth_notifier.dart';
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
  DateTime _calendarMonth = DateTime.now();
  Map<String, int> _calendarStudyMs = {};
  bool _isLoadingCalendar = true;
  int _calendarRequest = 0;

  @override
  void initState() {
    super.initState();
    _loadCalendarMonth();
  }

  Future<void> _loadCalendarMonth() async {
    final request = ++_calendarRequest;
    setState(() => _isLoadingCalendar = true);
    final user = ref.read(authStateProvider).user;
    if (user == null) {
      if (mounted) setState(() => _isLoadingCalendar = false);
      return;
    }
    final month = _calendarMonth;
    final firstQuarterMonth = ((month.month - 1) ~/ 3) * 3 + 1;
    final firstDay = DateTime(month.year, firstQuarterMonth, 1);
    final lastDay = DateTime(month.year, firstQuarterMonth + 3, 0);
    final repo = ref.read(rankRepositoryProvider);
    try {
      final byDay = await repo.fetchDailyStudyMs(
        userId: user.id,
        startDate: DateFormat('yyyy-MM-dd').format(firstDay),
        endDate: DateFormat('yyyy-MM-dd').format(lastDay),
      );
      if (mounted && request == _calendarRequest) {
        setState(() => _calendarStudyMs = byDay);
      }
    } catch (_) {
      // Keep the last confirmed map; loading must still terminate.
    } finally {
      if (mounted && request == _calendarRequest) {
        setState(() => _isLoadingCalendar = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(appTranslationProvider);
    final palette = context.palette;

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        title: Text(
          t.tr('planner_calendar_tab', fallback: 'Calendar'),
          style:
              AppTextStyles.titleLarge.copyWith(color: context.appTextPrimary),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Container(
          decoration: BoxDecoration(
            color: context.appSurface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: context.appBorder),
          ),
          padding: const EdgeInsets.all(24),
          child: StudyCalendar(
            dailyStudyTimeMs: _calendarStudyMs,
            month: _calendarMonth,
            isLoading: _isLoadingCalendar,
            onMonthChanged: (month) {
              setState(() => _calendarMonth = month);
              _loadCalendarMonth();
            },
          ),
        ),
      ),
    );
  }
}
