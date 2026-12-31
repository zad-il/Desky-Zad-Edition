import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/services/windows_alert_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../settings/settings_notifier.dart';
import '../../settings/widgets/alarm_sound_dialog.dart';
import '../pomodoro_models.dart';
import '../pomodoro_notifier.dart';

class PomodoroConfigDialog extends ConsumerStatefulWidget {
  const PomodoroConfigDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (_) => const PomodoroConfigDialog(),
    );
  }

  @override
  ConsumerState<PomodoroConfigDialog> createState() =>
      _PomodoroConfigDialogState();
}

class _PomodoroConfigDialogState extends ConsumerState<PomodoroConfigDialog> {
  late int _focusMinutes;
  late int _shortBreakMinutes;
  late int _longBreakMinutes;
  late int _lastNonZeroLongBreak;
  late int _cyclesBeforeLongBreak;
  late bool _autoStartBreak;
  late bool _autoStartFocus;
  late bool _enabled;

  late final TextEditingController _focusController;
  late final TextEditingController _shortBreakController;
  late final TextEditingController _cyclesController;
  late final TextEditingController _longBreakController;

  @override
  void initState() {
    super.initState();
    final cfg = ref.read(pomodoroNotifierProvider).config.normalized();
    _enabled = cfg.enabled;
    _focusMinutes = cfg.focusMinutes;
    _shortBreakMinutes = cfg.shortBreakMinutes;
    _longBreakMinutes = cfg.longBreakMinutes;
    _lastNonZeroLongBreak = cfg.longBreakMinutes > 0 ? cfg.longBreakMinutes : 15;
    _cyclesBeforeLongBreak = cfg.cyclesBeforeLongBreak;
    _autoStartBreak = cfg.autoStartBreak;
    _autoStartFocus = cfg.autoStartFocus;

    _focusController = TextEditingController(text: '$_focusMinutes');
    _shortBreakController = TextEditingController(text: '$_shortBreakMinutes');
    _cyclesController = TextEditingController(text: '$_cyclesBeforeLongBreak');
    _longBreakController = TextEditingController(
      text: '${_longBreakMinutes > 0 ? _longBreakMinutes : _lastNonZeroLongBreak}',
    );
  }

  @override
  void dispose() {
    _focusController.dispose();
    _shortBreakController.dispose();
    _cyclesController.dispose();
    _longBreakController.dispose();
    super.dispose();
  }

  Color _foregroundFor(Color bg) =>
      ThemeData.estimateBrightnessForColor(bg) == Brightness.dark
          ? Colors.white
          : const Color(0xFF14121B);

  void _syncController(TextEditingController c, int value) {
    final next = '$value';
    if (c.text != next) {
      c.value = TextEditingValue(
        text: next,
        selection: TextSelection.collapsed(offset: next.length),
      );
    }
  }

  void _applyPreset(PomodoroPreset preset) {
    setState(() {
      _focusMinutes = preset.focusMinutes;
      _shortBreakMinutes = preset.shortBreakMinutes;
      _longBreakMinutes = preset.longBreakMinutes;
      if (preset.longBreakMinutes > 0) {
        _lastNonZeroLongBreak = preset.longBreakMinutes;
      }
      _cyclesBeforeLongBreak = preset.cyclesBeforeLongBreak;
      _syncController(_focusController, _focusMinutes);
      _syncController(_shortBreakController, _shortBreakMinutes);
      _syncController(_cyclesController, _cyclesBeforeLongBreak);
      _syncController(
        _longBreakController,
        _longBreakMinutes > 0 ? _longBreakMinutes : _lastNonZeroLongBreak,
      );
    });
  }

  bool _matchesPreset(PomodoroPreset p) =>
      _focusMinutes == p.focusMinutes &&
      _shortBreakMinutes == p.shortBreakMinutes &&
      _longBreakMinutes == p.longBreakMinutes &&
      _cyclesBeforeLongBreak == p.cyclesBeforeLongBreak;

  void _setFocus(int value) {
    final clamped = value.clamp(1, 180).toInt();
    setState(() {
      _focusMinutes = clamped;
      _syncController(_focusController, clamped);
    });
  }

  void _setShortBreak(int value) {
    final clamped = value.clamp(1, 60).toInt();
    setState(() {
      _shortBreakMinutes = clamped;
      _syncController(_shortBreakController, clamped);
    });
  }

  void _setCycles(int value) {
    final clamped = value.clamp(1, 12).toInt();
    setState(() {
      _cyclesBeforeLongBreak = clamped;
      _syncController(_cyclesController, clamped);
    });
  }

  void _setLongBreak(int value) {
    final clamped = value.clamp(1, 90).toInt();
    setState(() {
      _longBreakMinutes = clamped;
      _lastNonZeroLongBreak = clamped;
      _syncController(_longBreakController, clamped);
    });
  }

  Future<void> _save() async {
    final parsedFocus = int.tryParse(_focusController.text.trim());
    final parsedShort = int.tryParse(_shortBreakController.text.trim());
    final parsedCycles = int.tryParse(_cyclesController.text.trim());
    final parsedLong = int.tryParse(_longBreakController.text.trim());

    final next = PomodoroConfig(
      enabled: _enabled,
      focusMinutes: parsedFocus ?? _focusMinutes,
      shortBreakMinutes: parsedShort ?? _shortBreakMinutes,
      longBreakMinutes: _longBreakMinutes == 0
          ? 0
          : (parsedLong ?? _longBreakMinutes),
      cyclesBeforeLongBreak: parsedCycles ?? _cyclesBeforeLongBreak,
      autoStartBreak: _autoStartBreak,
      autoStartFocus: _autoStartFocus,
    ).normalized();

    await ref.read(pomodoroNotifierProvider.notifier).updateConfig(next);
    if (mounted) Navigator.of(context).pop();
  }

  Widget _buildStepperRow({
    required String label,
    String? subtitle,
    required String unit,
    required Key fieldKey,
    required TextEditingController controller,
    required int value,
    required int min,
    required int max,
    required int step,
    required ValueChanged<int> onChanged,
    bool enabled = true,
  }) {
    final textColor = enabled ? context.appTextPrimary : context.appTextMuted;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: textColor,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: context.appTextMuted,
                      fontSize: 11,
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            onPressed: enabled && value > min
                ? () => onChanged(value - step)
                : null,
            icon: const Icon(Icons.remove_circle_outline_rounded, size: 20),
            color: context.appPrimary,
            disabledColor: context.appTextMuted.withValues(alpha: 0.4),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            visualDensity: VisualDensity.compact,
          ),
          SizedBox(
            width: 48,
            child: TextField(
              key: fieldKey,
              controller: controller,
              enabled: enabled,
              textAlign: TextAlign.center,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: TextStyle(
                color: textColor,
                fontSize: 13,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
              decoration: InputDecoration(
                isDense: true,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                filled: true,
                fillColor: context.appSurface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: context.appBorder),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: context.appBorder),
                ),
              ),
              onChanged: (raw) {
                final parsed = int.tryParse(raw.trim());
                if (parsed != null && parsed >= min && parsed <= max) {
                  onChanged(parsed);
                }
              },
            ),
          ),
          if (unit.isNotEmpty) ...[
            const SizedBox(width: 4),
            SizedBox(
              width: 24,
              child: Text(
                unit,
                style: TextStyle(
                  color: context.appTextSecondary,
                  fontSize: 11,
                ),
              ),
            ),
          ],
          IconButton(
            onPressed: enabled && value < max
                ? () => onChanged(value + step)
                : null,
            icon: const Icon(Icons.add_circle_outline_rounded, size: 20),
            color: context.appPrimary,
            disabledColor: context.appTextMuted.withValues(alpha: 0.4),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            visualDensity: VisualDensity.compact,
          ),
        ],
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
    final alarmLabel = resolveAlarmSoundLabel(alarmSound);
    final alarmText = alarmSound == 'mute'
        ? 'Muted'
        : '$alarmLabel ($repeatCount×)';
    final saveBg = context.appPrimary;
    final saveFg = _foregroundFor(saveBg);
    final longBreakEnabled = _longBreakMinutes > 0;
    final maxHeight = math.min<double>(
      640.0,
      math.max<double>(300.0, MediaQuery.sizeOf(context).height - 48.0),
    );

    return Dialog(
      backgroundColor: context.appCard,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: context.appBorder),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 420, maxHeight: maxHeight),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
              child: Row(
                children: [
                  Icon(Icons.tune_rounded,
                      color: context.appPrimary, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Pomodoro Schedule',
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
                    visualDensity: VisualDensity.compact,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Divider(color: context.appBorder, height: 1),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Quick Presets',
                      style: TextStyle(
                        color: context.appTextSecondary,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final preset in kPomodoroPresets)
                          ChoiceChip(
                            label: Text(preset.label),
                            selected: _matchesPreset(preset),
                            onSelected: (_) => _applyPreset(preset),
                            selectedColor:
                                context.appPrimary.withValues(alpha: 0.2),
                            backgroundColor: context.appSurface,
                            side: BorderSide(
                              color: _matchesPreset(preset)
                                  ? context.appPrimary
                                  : context.appBorder,
                            ),
                            labelStyle: TextStyle(
                              color: _matchesPreset(preset)
                                  ? context.appPrimary
                                  : context.appTextPrimary,
                              fontWeight: _matchesPreset(preset)
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              fontSize: 12,
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    _buildStepperRow(
                      label: 'Focus Duration',
                      unit: 'min',
                      fieldKey: const ValueKey('pomo-focus-field'),
                      controller: _focusController,
                      value: _focusMinutes,
                      min: 1,
                      max: 180,
                      step: 5,
                      onChanged: _setFocus,
                    ),
                    _buildStepperRow(
                      label: 'Short Break',
                      unit: 'min',
                      fieldKey: const ValueKey('pomo-short-field'),
                      controller: _shortBreakController,
                      value: _shortBreakMinutes,
                      min: 1,
                      max: 60,
                      step: 1,
                      onChanged: _setShortBreak,
                    ),
                    _buildStepperRow(
                      label: 'Sessions / Cycles',
                      unit: '×',
                      fieldKey: const ValueKey('pomo-cycles-field'),
                      controller: _cyclesController,
                      value: _cyclesBeforeLongBreak,
                      min: 1,
                      max: 12,
                      step: 1,
                      onChanged: _setCycles,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Long Break',
                                style: TextStyle(
                                  color: context.appTextPrimary,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                'After completing all cycles',
                                style: TextStyle(
                                  color: context.appTextMuted,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          longBreakEnabled ? 'On' : 'Off',
                          style: TextStyle(
                            color: longBreakEnabled
                                ? context.appPrimary
                                : context.appTextMuted,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Switch(
                          value: longBreakEnabled,
                          activeColor: context.appPrimary,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          onChanged: (on) {
                            setState(() {
                              if (on) {
                                _longBreakMinutes = _lastNonZeroLongBreak > 0
                                    ? _lastNonZeroLongBreak
                                    : 15;
                                _syncController(
                                    _longBreakController, _longBreakMinutes);
                              } else {
                                if (_longBreakMinutes > 0) {
                                  _lastNonZeroLongBreak = _longBreakMinutes;
                                }
                                _longBreakMinutes = 0;
                              }
                            });
                          },
                        ),
                      ],
                    ),
                    if (longBreakEnabled)
                      _buildStepperRow(
                        label: 'Long Break Duration',
                        unit: 'min',
                        fieldKey: const ValueKey('pomo-long-field'),
                        controller: _longBreakController,
                        value: _longBreakMinutes,
                        min: 1,
                        max: 90,
                        step: 5,
                        onChanged: _setLongBreak,
                      ),
                    const SizedBox(height: 8),
                    Divider(color: context.appBorder, height: 1),
                    SwitchListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      activeColor: context.appPrimary,
                      title: Text(
                        'Auto-start Break',
                        style: TextStyle(
                          color: context.appTextPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        'Pause study & start break timer automatically',
                        style: TextStyle(
                          color: context.appTextMuted,
                          fontSize: 11,
                        ),
                      ),
                      value: _autoStartBreak,
                      onChanged: (v) => setState(() => _autoStartBreak = v),
                    ),
                    SwitchListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      activeColor: context.appPrimary,
                      title: Text(
                        'Auto-start Focus',
                        style: TextStyle(
                          color: context.appTextPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        'Automatically resume study when break ends',
                        style: TextStyle(
                          color: context.appTextMuted,
                          fontSize: 11,
                        ),
                      ),
                      value: _autoStartFocus,
                      onChanged: (v) => setState(() => _autoStartFocus = v),
                    ),
                    Divider(color: context.appBorder, height: 1),
                    const SizedBox(height: 4),
                    InkWell(
                      onTap: () => AlarmSoundDialog.show(context),
                      borderRadius: BorderRadius.circular(10),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 4, vertical: 8),
                        child: Row(
                          children: [
                            Icon(
                              alarmSound == 'mute'
                                  ? Icons.notifications_off_outlined
                                  : Icons.notifications_active_outlined,
                              size: 18,
                              color: context.appPrimary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Alarm Sound · $alarmText',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: context.appTextPrimary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Icon(Icons.chevron_right,
                                size: 18, color: context.appTextMuted),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Divider(color: context.appBorder, height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(
                      'Cancel',
                      style: TextStyle(color: context.appTextSecondary),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: _save,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: saveBg,
                      foregroundColor: saveFg,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: Text(
                      'Save',
                      style: TextStyle(
                        color: saveFg,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
