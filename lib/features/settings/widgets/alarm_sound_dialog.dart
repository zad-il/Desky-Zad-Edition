import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/services/windows_alert_service.dart';
import '../../../core/theme/app_colors.dart';
import '../settings_notifier.dart';

class AlarmSoundDialog extends ConsumerStatefulWidget {
  const AlarmSoundDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (_) => const AlarmSoundDialog(),
    );
  }

  @override
  ConsumerState<AlarmSoundDialog> createState() => _AlarmSoundDialogState();
}

class _AlarmSoundDialogState extends ConsumerState<AlarmSoundDialog> {
  late final WindowsAlertService _alertService;
  List<AlarmSoundOption> _sounds = const [];
  bool _loading = true;
  String? _previewingId;
  int _previewToken = 0;

  @override
  void initState() {
    super.initState();
    _alertService = ref.read(windowsAlertServiceProvider);
    _loadSounds();
  }

  Future<void> _loadSounds() async {
    final sounds = await _alertService.listAvailableSounds();
    if (!mounted) return;
    setState(() {
      _sounds = sounds;
      _loading = false;
    });
  }

  @override
  void dispose() {
    _previewToken++;
    unawaited(_alertService.stopAlarm());
    super.dispose();
  }

  void _togglePreview(AlarmSoundOption option, int repeatCount) {
    if (_previewingId == option.id) {
      _previewToken++;
      setState(() => _previewingId = null);
      unawaited(_alertService.stopAlarm());
      return;
    }

    final token = ++_previewToken;
    setState(() => _previewingId = option.id);
    unawaited(
      _alertService.playAlarm(
        soundSetting: option.id,
        repeatCount: repeatCount,
        onFinished: () {
          if (mounted && token == _previewToken && _previewingId == option.id) {
            setState(() => _previewingId = null);
          }
        },
      ),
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
    final settingsNotifier = ref.read(settingsNotifierProvider.notifier);

    final options = <AlarmSoundOption>[
      AlarmSoundOption.defaultOption,
      AlarmSoundOption.muteOption,
      ..._sounds,
    ];

    return Dialog(
      backgroundColor: context.appCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: context.appBorder),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420, maxHeight: 440),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    alarmSound == 'mute'
                        ? Icons.notifications_off_outlined
                        : Icons.notifications_active_outlined,
                    color: context.appPrimary,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Pomodoro Alarm Sound',
                      style: TextStyle(
                        color: context.appTextPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close, color: context.appTextMuted),
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Repeat count',
                style: TextStyle(
                  color: context.appTextSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (var count = 1; count <= 5; count++)
                    ChoiceChip(
                      label: Text('$count×'),
                      selected: repeatCount == count,
                      onSelected: (_) =>
                          settingsNotifier.setAlarmRepeatCount(count),
                      selectedColor:
                          context.appPrimary.withValues(alpha: 0.22),
                      backgroundColor: context.appSurface,
                      labelStyle: TextStyle(
                        color: repeatCount == count
                            ? context.appPrimary
                            : context.appTextPrimary,
                        fontWeight: repeatCount == count
                            ? FontWeight.w700
                            : FontWeight.w500,
                        fontSize: 12,
                      ),
                      side: BorderSide(
                        color: repeatCount == count
                            ? context.appPrimary
                            : context.appBorder,
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Divider(color: context.appBorder, height: 1),
              const SizedBox(height: 8),
              Flexible(
                child: _loading
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(16),
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        itemCount: options.length,
                        separatorBuilder: (_, __) => Divider(
                          color: context.appBorder.withValues(alpha: 0.5),
                          height: 1,
                        ),
                        itemBuilder: (context, index) {
                          final option = options[index];
                          final isSelected = option.id == alarmSound ||
                              (alarmSound.isEmpty && option.id == 'default');
                          final isPreviewing = _previewingId == option.id;
                          final isMute = option.id == 'mute';
                          return ListTile(
                            dense: true,
                            contentPadding:
                                const EdgeInsets.symmetric(horizontal: 6),
                            leading: Icon(
                              isSelected
                                  ? Icons.check_circle_rounded
                                  : (isMute
                                      ? Icons.volume_off_rounded
                                      : Icons.music_note_rounded),
                              color: isSelected
                                  ? context.appPrimary
                                  : context.appTextMuted,
                              size: 20,
                            ),
                            title: Text(
                              option.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: context.appTextPrimary,
                                fontWeight: isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                fontSize: 13,
                              ),
                            ),
                            trailing: isMute
                                ? null
                                : IconButton(
                                    icon: Icon(
                                      isPreviewing
                                          ? Icons.stop_circle_outlined
                                          : Icons.play_circle_outline_rounded,
                                      color: isPreviewing
                                          ? AppColors.error
                                          : context.appPrimary,
                                      size: 20,
                                    ),
                                    tooltip: isPreviewing ? 'Stop' : 'Preview',
                                    onPressed: () =>
                                        _togglePreview(option, repeatCount),
                                  ),
                            onTap: () => settingsNotifier.setAlarmSound(
                              option.id,
                            ),
                          );
                        },
                      ),
              ),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Done'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
