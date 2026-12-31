import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/cdn/cdn_resolver.dart';
import '../../core/services/windows_alert_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/localization/app_translation.dart';
import '../../core/constants/app_constants.dart';
import '../../shared/widgets/studicon_avatar.dart';
import '../auth/auth_notifier.dart';
import '../settings/settings_notifier.dart';
import '../settings/widgets/alarm_sound_dialog.dart';
import '../settings/widgets/select_country_dialog.dart';
import '../timer/timer_notifier.dart';
import '../settings/widgets/change_password_dialog.dart';
import '../settings/widgets/theme_selection_dialog.dart';
import '../settings/theme_notifier.dart';
import 'widgets/delete_account_dialog.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  String _getPlatformDisplay() {
    if (Platform.isWindows) {
      return 'Desky Desktop (Windows x64)';
    } else if (Platform.isMacOS) {
      return 'Desky Desktop (macOS)';
    } else if (Platform.isLinux) {
      return 'Desky Desktop (Linux x64)';
    }
    return 'Desky Desktop (${Platform.operatingSystem})';
  }

  IconData _getPlatformIcon() {
    if (Platform.isMacOS) {
      return Icons.desktop_mac;
    } else if (Platform.isWindows) {
      return Icons.desktop_windows;
    }
    return Icons.computer;
  }

  String _formatHours(int ms) {
    final mins = ms ~/ 60000;
    final h = mins ~/ 60;
    final m = mins % 60;
    return '${h}h ${m}m';
  }

  void _showEditNicknameDialog(
      BuildContext context, WidgetRef ref, String currentName) {
    final t = ref.read(appTranslationProvider);
    showDialog(
      context: context,
      builder: (_) => _ProfileTextDialog(
        initialValue: currentName,
        title: t.tr('edit_nickname', fallback: 'Edit Nickname'),
        hintText: t.tr('nickname', fallback: 'Enter your new nickname'),
        cancelLabel: t.tr('cancel', fallback: 'Cancel'),
        saveLabel: t.tr('save', fallback: 'Save'),
        allowEmpty: false,
        successMessage:
            t.tr('success', fallback: 'Nickname updated successfully!'),
        errorMessage: t.tr(
          'error_nickname',
          fallback: 'Could not change your nickname on the server',
        ),
        onSubmit: (newName) =>
            ref.read(authStateProvider.notifier).updateNickname(newName),
      ),
    );
  }

  void _showEditStatusMsgDialog(
      BuildContext context, WidgetRef ref, String currentStatus) {
    final t = ref.read(appTranslationProvider);
    showDialog(
      context: context,
      builder: (_) => _ProfileTextDialog(
        initialValue: currentStatus,
        title: t.tr('edit_status_msg', fallback: 'Edit Status Message'),
        hintText: t.tr(
          'status_msg_hint',
          fallback: 'Enter your status message...',
        ),
        cancelLabel: t.tr('cancel', fallback: 'Cancel'),
        saveLabel: t.tr('save', fallback: 'Save'),
        allowEmpty: true,
        successMessage:
            t.tr('success', fallback: 'Status message updated!'),
        errorMessage: t.tr(
          'error_status',
          fallback: 'Could not update your status on the server',
        ),
        onSubmit: (newStatus) =>
            ref.read(authStateProvider.notifier).updateStatusMessage(newStatus),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authStateProvider);
    final t = ref.watch(appTranslationProvider);
    final user = authState.user;
    final activeTheme = ref.watch(themeNotifierProvider);
    final errorTextColor =
        ThemeData.estimateBrightnessForColor(context.appCard) == Brightness.dark
            ? AppColors.error
            : const Color(0xFFB3261E);

    return Scaffold(
      backgroundColor: activeTheme.background,
      appBar: AppBar(
        title: Text(
            '${t.tr('profile', fallback: 'Profile')} & ${t.tr('settings', fallback: 'Settings')}',
            style: AppTextStyles.titleLarge
                .copyWith(color: context.appTextPrimary)),
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(
          MediaQuery.sizeOf(context).width < 520 ? 16 : 32,
        ),
        child: Column(
          children: [
            Container(
              decoration: BoxDecoration(
                color: activeTheme.card,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: activeTheme.border),
              ),
              padding: EdgeInsets.all(
                MediaQuery.sizeOf(context).width < 520 ? 16 : 24,
              ),
              child: Row(
                children: [
                  Consumer(
                    builder: (context, ref, _) {
                      final timer = ref.watch(
                        timerNotifierProvider.select(
                          (s) => (
                            isRunning: s.isRunning,
                            isPaused: s.isPaused,
                            todayTotalMs: s.todayTotalMs,
                            dailyGoalMinutes: s.dailyGoalMinutes,
                          ),
                        ),
                      );
                      final pose = CdnResolver.resolvePose(
                        isStudying: timer.isRunning,
                        isPaused: timer.isPaused,
                        studyMs: timer.todayTotalMs,
                        dailyGoalMs: timer.dailyGoalMinutes * 60000,
                      );
                      return StudiconAvatar(
                        studiconId: user?.studiconId ?? -1,
                        customAvatarUrl: user?.profilePhotoUrl,
                        pose: pose,
                        isStudying: timer.isRunning && !timer.isPaused,
                        size: MediaQuery.sizeOf(context).width < 520 ? 64 : 80,
                      );
                    },
                  ),
                  SizedBox(
                    width: MediaQuery.sizeOf(context).width < 520 ? 14 : 24,
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                user?.name ?? 'YPT Student',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: context.appTextPrimary,
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            IconButton(
                              icon: Icon(Icons.edit,
                                  size: 18, color: context.appPrimary),
                              tooltip: t.tr('edit', fallback: 'Edit Nickname'),
                              onPressed: () => _showEditNicknameDialog(
                                context,
                                ref,
                                user?.name ?? '',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                user?.statusMessage.isNotEmpty == true
                                    ? '"${user!.statusMessage}"'
                                    : t.tr('no_status_msg',
                                        fallback: 'No status message'),
                                style: TextStyle(
                                  color: context.appTextSecondary,
                                  fontSize: 13,
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                            ),
                            IconButton(
                              icon: Icon(Icons.mode_comment_outlined,
                                  size: 16, color: context.appTextMuted),
                              tooltip: t.tr('edit',
                                  fallback: 'Edit Status Message'),
                              onPressed: () => _showEditStatusMsgDialog(
                                context,
                                ref,
                                user?.statusMessage ?? '',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          user?.email ?? 'contact@tgclab.com',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: context.appTextMuted,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color:
                                    context.appPrimary.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                'ID: ${user?.id ?? 0}',
                                style: TextStyle(
                                  color: context.appTextPrimary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            ActionChip(
                              backgroundColor: context.appSurface,
                              side: BorderSide(color: context.appBorder),
                              avatar: const Icon(Icons.school,
                                  size: 14, color: AppColors.warning),
                              label: Text(
                                user?.categoryName.isNotEmpty == true
                                    ? user!.categoryName
                                    : t.tr('graduation', fallback: 'Undergraduate'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    color: context.appTextPrimary,
                                    fontSize: 12),
                              ),
                              onPressed: () async {
                                final settingsNotifier =
                                    ref.read(settingsNotifierProvider.notifier);
                                if (ref
                                    .read(settingsNotifierProvider)
                                    .countryCategories
                                    .isEmpty) {
                                  await settingsNotifier.loadCategories();
                                }
                                if (!context.mounted) return;
                                showDialog(
                                  context: context,
                                  builder: (context) => Consumer(
                                    builder: (context, ref, _) {
                                      final cats = ref
                                          .watch(settingsNotifierProvider)
                                          .countryCategories;
                                      return AlertDialog(
                                        backgroundColor: context.appCard,
                                        insetPadding: const EdgeInsets.all(16),
                                        title: Text(
                                          t.tr('category',
                                              fallback:
                                                  'Select Category / Goal'),
                                          style: TextStyle(
                                              color: context.appTextPrimary,
                                              fontSize: 18,
                                              fontWeight: FontWeight.bold),
                                        ),
                                        content: SizedBox(
                                          width: (MediaQuery.sizeOf(context)
                                                      .width -
                                                  48)
                                              .clamp(260.0, 420.0)
                                              .toDouble(),
                                          height: (MediaQuery.sizeOf(context)
                                                      .height -
                                                  190)
                                              .clamp(180.0, 480.0)
                                              .toDouble(),
                                          child: cats.isEmpty
                                              ? Center(
                                                  child: Text(
                                                    t.tr('loading_categories',
                                                        fallback:
                                                            'Loading region categories...'),
                                                    style: TextStyle(
                                                        color: context
                                                            .appTextMuted),
                                                  ),
                                                )
                                              : ListView.builder(
                                                  itemCount: cats.length,
                                                  itemBuilder: (context, idx) {
                                                    final cat = cats[idx];
                                                    final isSelected =
                                                        user?.categoryId ==
                                                            cat.id;
                                                    final prevSection = idx > 0
                                                        ? cats[idx - 1].section
                                                        : '';
                                                    final showSectionHeader =
                                                        cat.section
                                                                .isNotEmpty &&
                                                            cat.section !=
                                                                prevSection;
                                                    return Column(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .start,
                                                      children: [
                                                        if (showSectionHeader)
                                                          Padding(
                                                            padding:
                                                                const EdgeInsets
                                                                    .only(
                                                                    top: 12,
                                                                    bottom: 4,
                                                                    left: 8),
                                                            child: Text(
                                                              cat.section,
                                                              style: TextStyle(
                                                                color: context
                                                                    .appPrimary,
                                                                fontSize: 12,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .bold,
                                                              ),
                                                            ),
                                                          ),
                                                        ListTile(
                                                          dense: true,
                                                          shape: RoundedRectangleBorder(
                                                              borderRadius:
                                                                  BorderRadius
                                                                      .circular(
                                                                          8)),
                                                          tileColor: isSelected
                                                              ? context
                                                                  .appPrimary
                                                                  .withValues(
                                                                      alpha:
                                                                          0.15)
                                                              : null,
                                                          title: Text(
                                                            cat.title,
                                                            style: TextStyle(
                                                              color: isSelected
                                                                  ? context
                                                                      .appPrimary
                                                                  : context
                                                                      .appTextPrimary,
                                                              fontSize: 14,
                                                              fontWeight: isSelected
                                                                  ? FontWeight
                                                                      .w600
                                                                  : FontWeight
                                                                      .normal,
                                                            ),
                                                          ),
                                                          trailing: isSelected
                                                              ? Icon(
                                                                  Icons.check,
                                                                  color: context
                                                                      .appPrimary,
                                                                  size: 18)
                                                              : null,
                                                          onTap: () async {
                                                            Navigator.of(
                                                                    context)
                                                                .pop();
                                                            final ok = await ref
                                                                .read(authStateProvider
                                                                    .notifier)
                                                                .updateCategory(
                                                                    cat.id,
                                                                    cat.title);
                                                            if (context
                                                                .mounted) {
                                                              ScaffoldMessenger
                                                                      .of(context)
                                                                  .showSnackBar(
                                                                SnackBar(
                                                                  content: Text(
                                                                    ok
                                                                        ? '${t.tr("category_changed_to", fallback: "Category changed to")} ${cat.title}'
                                                                        : t.tr(
                                                                            'category_change_fail',
                                                                            fallback:
                                                                                'Failed to update category'),
                                                                  ),
                                                                  backgroundColor: ok
                                                                      ? AppColors
                                                                          .success
                                                                      : AppColors
                                                                          .error,
                                                                ),
                                                              );
                                                            }
                                                          },
                                                        ),
                                                      ],
                                                    );
                                                  },
                                                ),
                                        ),
                                        actions: [
                                          TextButton(
                                            onPressed: () =>
                                                Navigator.of(context).pop(),
                                            child: Text(
                                                t.tr('cancel',
                                                    fallback: 'Cancel'),
                                                style: TextStyle(
                                                    color:
                                                        context.appTextMuted)),
                                          ),
                                        ],
                                      );
                                    },
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Quick Stats Row
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: context.appCard,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: context.appBorder),
                    ),
                    child: Column(
                      children: [
                        Icon(Icons.timer, color: activeTheme.primary, size: 28),
                        const SizedBox(height: 8),
                        Consumer(
                          builder: (context, ref, _) {
                            final todayMinutes = ref.watch(
                              timerNotifierProvider
                                  .select((s) => s.todayTotalMs ~/ 60000),
                            );
                            return Text(
                              _formatHours(todayMinutes * 60000),
                              style: TextStyle(
                                  color: context.appTextPrimary,
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold),
                            );
                          },
                        ),
                        const SizedBox(height: 4),
                        Text(
                            t.tr('today_total_study_time',
                                fallback: 'Studied Today'),
                            style: TextStyle(
                                color: context.appTextMuted, fontSize: 12)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: context.appCard,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: context.appBorder),
                    ),
                    child: Column(
                      children: [
                        const Icon(Icons.book_rounded,
                            color: AppColors.success, size: 28),
                        const SizedBox(height: 8),
                        Consumer(
                          builder: (context, ref, _) {
                            final subjectCount = ref.watch(
                              timerNotifierProvider
                                  .select((s) => s.subjects.length),
                            );
                            return Text(
                              '$subjectCount',
                              style: TextStyle(
                                  color: context.appTextPrimary,
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold),
                            );
                          },
                        ),
                        const SizedBox(height: 4),
                        Text(t.tr('subjects', fallback: 'Subjects'),
                            style: TextStyle(
                                color: context.appTextMuted, fontSize: 12)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: context.appCard,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: context.appBorder),
                    ),
                    child: Column(
                      children: [
                        const Icon(Icons.groups_rounded,
                            color: AppColors.accent, size: 28),
                        const SizedBox(height: 8),
                        Text(
                          '${user?.userGroups.length ?? 0}',
                          style: TextStyle(
                              color: context.appTextPrimary,
                              fontSize: 20,
                              fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 4),
                        Text(t.tr('my_groups', fallback: 'My Groups'),
                            style: TextStyle(
                                color: context.appTextMuted, fontSize: 12)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 32),

            // Settings Section
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                  '${t.tr('settings', fallback: 'Settings')} & ${t.tr('device', fallback: 'Device')}',
                  style: AppTextStyles.titleMedium
                      .copyWith(color: context.appTextPrimary)),
            ),
            const SizedBox(height: 16),

            Builder(builder: (context) {
              final settingsState = ref.watch(settingsNotifierProvider);
              final country = settingsState.selectedCountry;

              return Material(
                color: context.appCard,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: context.appBorder),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    ListTile(
                      leading: Icon(Icons.public, color: context.appPrimary),
                      title: Text(t.tr('region', fallback: 'Region / Country'),
                          style: TextStyle(color: context.appTextPrimary)),
                      subtitle: Text(
                        '${country.formattedName} (${country.code})',
                        style: TextStyle(color: context.appTextSecondary),
                      ),
                      trailing: Icon(Icons.chevron_right,
                          color: context.appTextMuted),
                      onTap: () => SelectCountryDialog.show(context),
                    ),
                    Divider(color: context.appBorder, height: 1),
                    ListTile(
                      leading:
                          Icon(Icons.access_time, color: context.appPrimary),
                      title: Text(
                          t.tr('timezone', fallback: 'Region Timezone'),
                          style: TextStyle(color: context.appTextPrimary)),
                      subtitle: Text(
                        '${country.timezone} (${country.gmtDisplay})',
                        style: TextStyle(color: context.appTextSecondary),
                      ),
                    ),
                    Divider(color: context.appBorder, height: 1),
                    ListTile(
                      leading:
                          Icon(_getPlatformIcon(), color: context.appPrimary),
                      title: Text(t.tr('platform', fallback: 'Platform'),
                          style: TextStyle(color: context.appTextPrimary)),
                      subtitle: Text(_getPlatformDisplay(),
                          style: TextStyle(color: context.appTextSecondary)),
                    ),
                    Divider(color: context.appBorder, height: 1),
                    ListTile(
                      leading:
                          Icon(Icons.info_outline, color: context.appPrimary),
                      title: Text(
                          t.tr('version', fallback: 'Client Version'),
                          style: TextStyle(color: context.appTextPrimary)),
                      subtitle: Text('v${AppConstants.appVersion} (API v8.1.0)',
                          style: TextStyle(color: context.appTextSecondary)),
                    ),
                  ],
                ),
              );
            }),
            const SizedBox(height: 32),

            // Study & Routine Preferences Section
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                t.tr('study_preferences',
                    fallback: 'Study & Routine Preferences'),
                style: AppTextStyles.titleMedium
                    .copyWith(color: context.appTextPrimary),
              ),
            ),
            const SizedBox(height: 16),

            Material(
              color: context.appCard,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: context.appBorder),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  ListTile(
                    leading:
                        Icon(Icons.palette_outlined, color: context.appPrimary),
                    title: Text(
                        t.tr('theme_appearance', fallback: 'Appearance & Theme'),
                        style: TextStyle(color: context.appTextPrimary)),
                    subtitle: Text(
                      t.tr(activeTheme.nameKey, fallback: activeTheme.id),
                      style: TextStyle(
                          color: context.appTextSecondary, fontSize: 12),
                    ),
                    trailing:
                        Icon(Icons.chevron_right, color: context.appTextMuted),
                    onTap: () => ThemeSelectionDialog.show(context),
                  ),
                  Divider(color: context.appBorder, height: 1),
                  Builder(builder: (context) {
                    final appFont = ref.watch(
                      settingsNotifierProvider.select((s) => s.appFont),
                    );
                    final dayResetHour = ref.watch(
                      settingsNotifierProvider.select((s) => s.dayResetHour),
                    );
                    final showRestTime = ref.watch(
                      settingsNotifierProvider.select((s) => s.showRestTime),
                    );
                    final settingsNotifier =
                        ref.read(settingsNotifierProvider.notifier);

                    return Column(
                      children: [
                        ListTile(
                          leading: Icon(Icons.font_download_outlined,
                              color: context.appPrimary),
                          title: Text(
                            t.tr('app_font', fallback: 'Font'),
                            style: TextStyle(color: context.appTextPrimary),
                          ),
                          subtitle: Text(
                            appFontLabel(appFont),
                            style: TextStyle(
                                color: context.appTextSecondary, fontSize: 12),
                          ),
                          trailing: _FontPickerDropdown(
                            value: normalizeAppFont(appFont),
                            onChanged: (val) =>
                                settingsNotifier.setAppFont(val),
                          ),
                        ),
                        Divider(color: context.appBorder, height: 1),
                        ListTile(
                          leading: const Icon(Icons.access_time_filled,
                              color: AppColors.warning),
                          title: Text(
                            t.tr('day_start_hour',
                                fallback: 'Study Day Start (Reset)'),
                            style: TextStyle(color: context.appTextPrimary),
                          ),
                          subtitle: Text(
                            t.tr('day_start_hour_desc',
                                fallback:
                                    'Day turnover hour for charts and daily log'),
                            style: TextStyle(
                                color: context.appTextSecondary, fontSize: 12),
                          ),
                          trailing: () {
                            final hours = <int>{
                              for (var i = 0; i < 12; i++) i,
                              if (dayResetHour >= 0 && dayResetHour <= 23)
                                dayResetHour,
                            }.toList()
                              ..sort();
                            final safeValue = hours.contains(dayResetHour)
                                ? dayResetHour
                                : hours.first;
                            return DropdownButton<int>(
                              key: const ValueKey('day-reset-hour-dropdown'),
                              value: safeValue,
                              dropdownColor: context.appSurface,
                              style: TextStyle(
                                  color: context.appTextPrimary, fontSize: 14),
                              underline: const SizedBox(),
                              items: hours.map((h) {
                                final hour12 = h == 0
                                    ? 12
                                    : (h > 12 ? h - 12 : h);
                                final suffix = h < 12 ? 'AM' : 'PM';
                                final label =
                                    '${hour12.toString().padLeft(2, '0')}:00 $suffix';
                                return DropdownMenuItem<int>(
                                  value: h,
                                  child: Text(label),
                                );
                              }).toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  settingsNotifier.setDayResetHour(val);
                                }
                              },
                            );
                          }(),
                        ),
                        Divider(color: context.appBorder, height: 1),
                        SwitchListTile(
                          activeColor: context.appPrimary,
                          title: Text(
                            t.tr('drawer_settings_menu_show_rest',
                                fallback: 'Show break time'),
                            style: TextStyle(color: context.appTextPrimary),
                          ),
                          subtitle: Text(
                            t.tr('show_rest_desc',
                                fallback:
                                    'Show pauses and breaks in the daily log'),
                            style: TextStyle(
                                color: context.appTextSecondary, fontSize: 12),
                          ),
                          value: showRestTime,
                          onChanged: (val) =>
                              settingsNotifier.toggleShowRestTime(val),
                        ),
                        Divider(color: context.appBorder, height: 1),
                        const _AlarmSoundTile(),
                      ],
                    );
                  }),
                ],
              ),
            ),
            const SizedBox(height: 32),

            // Account Security Section
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                t.tr('account_security', fallback: 'Account Security'),
                style: AppTextStyles.titleMedium
                    .copyWith(color: context.appTextPrimary),
              ),
            ),
            const SizedBox(height: 16),

            Material(
              color: context.appCard,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: context.appBorder),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  ListTile(
                    leading: Icon(Icons.lock_reset_rounded,
                        color: context.appPrimary),
                    title: Text(
                        t.tr('drawer_settings_reset_password_title',
                            fallback: 'Change password'),
                        style: TextStyle(color: context.appTextPrimary)),
                    subtitle: Text(
                      t.tr('change_password_subtitle',
                          fallback: 'Update your sign-in password'),
                      style: TextStyle(
                          color: context.appTextSecondary, fontSize: 12),
                    ),
                    trailing:
                        Icon(Icons.chevron_right, color: context.appTextMuted),
                    onTap: () => ChangePasswordDialog.show(context),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),

            // Danger Zone Section
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                t.tr('danger_zone', fallback: 'Danger Zone'),
                style: TextStyle(
                  color: errorTextColor,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 16),

            Material(
              color: context.appCard,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: AppColors.error.withValues(alpha: 0.3)),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  ListTile(
                    leading:
                        const Icon(Icons.logout_rounded, color: AppColors.error),
                    title: Text(
                      t.tr('logout', fallback: 'Log out'),
                      style: TextStyle(
                        color: errorTextColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    trailing:
                        const Icon(Icons.chevron_right, color: AppColors.error),
                    onTap: () => ref.read(authStateProvider.notifier).logout(),
                  ),
                  Divider(
                    color: AppColors.error.withValues(alpha: 0.2),
                    height: 1,
                  ),
                  ListTile(
                    leading:
                        const Icon(Icons.delete_forever, color: AppColors.error),
                    title: Text(
                      t.tr('delete_account', fallback: 'Delete My Account'),
                      style: TextStyle(
                        color: errorTextColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      t.tr('delete_account_desc',
                          fallback:
                              'Permanently delete your data, history, and leave all groups'),
                      style: TextStyle(
                          color: context.appTextSecondary, fontSize: 12),
                    ),
                    trailing:
                        const Icon(Icons.chevron_right, color: AppColors.error),
                    onTap: () => DeleteAccountDialog.show(context),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}

class _ProfileTextDialog extends StatefulWidget {
  final String initialValue;
  final String title;
  final String hintText;
  final String cancelLabel;
  final String saveLabel;
  final bool allowEmpty;
  final String successMessage;
  final String errorMessage;
  final Future<bool> Function(String value) onSubmit;

  const _ProfileTextDialog({
    required this.initialValue,
    required this.title,
    required this.hintText,
    required this.cancelLabel,
    required this.saveLabel,
    required this.allowEmpty,
    required this.successMessage,
    required this.errorMessage,
    required this.onSubmit,
  });

  @override
  State<_ProfileTextDialog> createState() => _ProfileTextDialogState();
}

class _ProfileTextDialogState extends State<_ProfileTextDialog> {
  late final TextEditingController _controller;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _handleSave() async {
    final value = _controller.text.trim();
    if (!widget.allowEmpty && value.isEmpty) return;

    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _isSaving = true);

    final success = await widget.onSubmit(value);
    if (!mounted) return;
    navigator.pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text(success ? widget.successMessage : widget.errorMessage),
        backgroundColor: success ? AppColors.success : AppColors.error,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: context.appCard,
      title: Text(
        widget.title,
        style: TextStyle(color: context.appTextPrimary),
      ),
      content: TextField(
        controller: _controller,
        style: TextStyle(color: context.appTextPrimary),
        decoration: InputDecoration(
          hintText: widget.hintText,
          hintStyle: TextStyle(color: context.appTextMuted),
          filled: true,
          fillColor: context.appSurface,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: context.appBorder),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
          child: Text(
            widget.cancelLabel,
            style: TextStyle(color: context.appTextMuted),
          ),
        ),
        ElevatedButton(
          onPressed: _isSaving ? null : _handleSave,
          style: ElevatedButton.styleFrom(backgroundColor: context.appPrimary),
          child: Text(
            widget.saveLabel,
            style: TextStyle(color: Theme.of(context).colorScheme.onPrimary),
          ),
        ),
      ],
    );
  }
}

class _FontPickerDropdown extends StatefulWidget {
  final String value;
  final ValueChanged<String> onChanged;

  const _FontPickerDropdown({
    required this.value,
    required this.onChanged,
  });

  @override
  State<_FontPickerDropdown> createState() => _FontPickerDropdownState();
}

class _FontPickerDropdownState extends State<_FontPickerDropdown> {
  final FocusNode _focusNode = FocusNode(
    canRequestFocus: false,
    skipTraversal: true,
  );

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final normalized = normalizeAppFont(widget.value);
    return Container(
      decoration: BoxDecoration(
        color: context.appSurface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: context.appBorder),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: normalized,
          focusNode: _focusNode,
          focusColor: Colors.transparent,
          dropdownColor: context.appSurface,
          borderRadius: BorderRadius.circular(12),
          menuMaxHeight: 320,
          itemHeight: 48,
          iconEnabledColor: context.appTextSecondary,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          style: TextStyle(color: context.appTextPrimary, fontSize: 14),
          selectedItemBuilder: (context) => kAppFontOptions.map((option) {
            return Align(
              alignment: Alignment.centerLeft,
              child: Text(
                option.label,
                style: TextStyle(
                  color: context.appTextPrimary,
                  fontSize: 14,
                  fontFamily: option.value.isEmpty ? null : option.value,
                ),
              ),
            );
          }).toList(),
          items: kAppFontOptions.map((option) {
            return DropdownMenuItem<String>(
              value: option.value,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: Text(
                  option.label,
                  style: TextStyle(
                    color: context.appTextPrimary,
                    fontSize: 14,
                    fontFamily: option.value.isEmpty ? null : option.value,
                  ),
                ),
              ),
            );
          }).toList(),
          onChanged: (val) {
            if (val != null) {
              widget.onChanged(val);
            }
            FocusManager.instance.primaryFocus?.unfocus();
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              _focusNode.unfocus();
              FocusManager.instance.primaryFocus?.unfocus();
            });
          },
        ),
      ),
    );
  }
}

class _AlarmSoundTile extends ConsumerStatefulWidget {
  const _AlarmSoundTile();

  @override
  ConsumerState<_AlarmSoundTile> createState() => _AlarmSoundTileState();
}

class _AlarmSoundTileState extends ConsumerState<_AlarmSoundTile> {
  late final WindowsAlertService _alertService;
  bool _previewing = false;

  @override
  void initState() {
    super.initState();
    _alertService = ref.read(windowsAlertServiceProvider);
  }

  @override
  void dispose() {
    if (_previewing) {
      _alertService.stopAlarm();
    }
    super.dispose();
  }

  Future<void> _togglePreview(String alarmSound, int repeatCount) async {
    if (_previewing) {
      await _alertService.stopAlarm();
      if (mounted) setState(() => _previewing = false);
      return;
    }
    setState(() => _previewing = true);
    await _alertService.playAlarm(
      soundSetting: alarmSound,
      repeatCount: repeatCount,
      onFinished: () {
        if (mounted) setState(() => _previewing = false);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final alarmSound = ref.watch(
      settingsNotifierProvider.select((s) => s.alarmSound),
    );
    final repeatCount = ref.watch(
      settingsNotifierProvider.select((s) => s.alarmRepeatCount),
    );
    final isMuted = alarmSound == 'mute';
    final label = resolveAlarmSoundLabel(alarmSound);

    return ListTile(
      leading: Icon(
        isMuted
            ? Icons.notifications_off_outlined
            : Icons.notifications_active_outlined,
        color: context.appPrimary,
      ),
      title: Text(
        'Pomodoro Alarm Sound',
        style: TextStyle(color: context.appTextPrimary),
      ),
      subtitle: Text(
        isMuted ? 'Muted' : '$label · $repeatCount×',
        style: TextStyle(color: context.appTextSecondary, fontSize: 12),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: Icon(
              _previewing
                  ? Icons.stop_circle_outlined
                  : Icons.play_circle_outline_rounded,
              color: isMuted
                  ? context.appTextMuted
                  : (_previewing ? AppColors.error : context.appPrimary),
              size: 20,
            ),
            tooltip: _previewing ? 'Stop' : 'Preview',
            onPressed:
                isMuted ? null : () => _togglePreview(alarmSound, repeatCount),
          ),
          Icon(Icons.chevron_right, color: context.appTextMuted),
        ],
      ),
      onTap: () => AlarmSoundDialog.show(context),
    );
  }
}
