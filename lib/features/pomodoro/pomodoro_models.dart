import 'dart:convert';

enum PomodoroPhase { idle, focus, shortBreak, longBreak }

class PomodoroPreset {
  final String label;
  final int focusMinutes;
  final int shortBreakMinutes;
  final int longBreakMinutes;
  final int cyclesBeforeLongBreak;

  const PomodoroPreset({
    required this.label,
    required this.focusMinutes,
    required this.shortBreakMinutes,
    required this.longBreakMinutes,
    required this.cyclesBeforeLongBreak,
  });
}

const List<PomodoroPreset> kPomodoroPresets = [
  PomodoroPreset(
    label: '25/5',
    focusMinutes: 25,
    shortBreakMinutes: 5,
    longBreakMinutes: 15,
    cyclesBeforeLongBreak: 4,
  ),
  PomodoroPreset(
    label: '30/5',
    focusMinutes: 30,
    shortBreakMinutes: 5,
    longBreakMinutes: 15,
    cyclesBeforeLongBreak: 4,
  ),
  PomodoroPreset(
    label: '45/15',
    focusMinutes: 45,
    shortBreakMinutes: 15,
    longBreakMinutes: 30,
    cyclesBeforeLongBreak: 3,
  ),
  PomodoroPreset(
    label: '50/10',
    focusMinutes: 50,
    shortBreakMinutes: 10,
    longBreakMinutes: 20,
    cyclesBeforeLongBreak: 2,
  ),
];

class PomodoroConfig {
  static const String storageKey = 'pomodoro_config_v1';

  final bool enabled;
  final int focusMinutes;
  final int shortBreakMinutes;
  final int longBreakMinutes;
  final int cyclesBeforeLongBreak;
  final bool autoStartBreak;
  final bool autoStartFocus;

  const PomodoroConfig({
    this.enabled = false,
    this.focusMinutes = 25,
    this.shortBreakMinutes = 5,
    this.longBreakMinutes = 15,
    this.cyclesBeforeLongBreak = 4,
    this.autoStartBreak = true,
    this.autoStartFocus = false,
  });

  PomodoroConfig normalized() {
    return PomodoroConfig(
      enabled: enabled,
      focusMinutes: focusMinutes.clamp(1, 180).toInt(),
      shortBreakMinutes: shortBreakMinutes.clamp(1, 60).toInt(),
      longBreakMinutes: longBreakMinutes.clamp(0, 90).toInt(),
      cyclesBeforeLongBreak: cyclesBeforeLongBreak.clamp(1, 12).toInt(),
      autoStartBreak: autoStartBreak,
      autoStartFocus: autoStartFocus,
    );
  }

  PomodoroConfig copyWith({
    bool? enabled,
    int? focusMinutes,
    int? shortBreakMinutes,
    int? longBreakMinutes,
    int? cyclesBeforeLongBreak,
    bool? autoStartBreak,
    bool? autoStartFocus,
  }) {
    return PomodoroConfig(
      enabled: enabled ?? this.enabled,
      focusMinutes: focusMinutes ?? this.focusMinutes,
      shortBreakMinutes: shortBreakMinutes ?? this.shortBreakMinutes,
      longBreakMinutes: longBreakMinutes ?? this.longBreakMinutes,
      cyclesBeforeLongBreak:
          cyclesBeforeLongBreak ?? this.cyclesBeforeLongBreak,
      autoStartBreak: autoStartBreak ?? this.autoStartBreak,
      autoStartFocus: autoStartFocus ?? this.autoStartFocus,
    ).normalized();
  }

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'focusMinutes': focusMinutes,
        'shortBreakMinutes': shortBreakMinutes,
        'longBreakMinutes': longBreakMinutes,
        'cyclesBeforeLongBreak': cyclesBeforeLongBreak,
        'autoStartBreak': autoStartBreak,
        'autoStartFocus': autoStartFocus,
      };

  String toJsonString() => jsonEncode(toJson());

  static int _asInt(dynamic value, int fallback) {
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim()) ?? fallback;
    return fallback;
  }

  factory PomodoroConfig.fromJson(Map<String, dynamic> json) {
    return PomodoroConfig(
      enabled: json['enabled'] as bool? ?? false,
      focusMinutes: _asInt(json['focusMinutes'], 25),
      shortBreakMinutes: _asInt(json['shortBreakMinutes'], 5),
      longBreakMinutes: _asInt(json['longBreakMinutes'], 15),
      cyclesBeforeLongBreak: _asInt(json['cyclesBeforeLongBreak'], 4),
      autoStartBreak: json['autoStartBreak'] as bool? ?? true,
      autoStartFocus: json['autoStartFocus'] as bool? ?? false,
    ).normalized();
  }

  static PomodoroConfig? tryParse(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return PomodoroConfig.fromJson(decoded);
      }
      if (decoded is Map) {
        return PomodoroConfig.fromJson(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {}
    return null;
  }
}

class PomodoroState {
  final PomodoroConfig config;
  final PomodoroPhase phase;
  final int currentCycle;
  final int completedFocusCount;
  final DateTime? phaseEndsAt;
  final int remainingMs;
  final int phaseTotalMs;
  final bool isPaused;
  final bool awaitingNextPhase;
  final bool isAlarmRinging;

  const PomodoroState({
    this.config = const PomodoroConfig(),
    this.phase = PomodoroPhase.idle,
    this.currentCycle = 1,
    this.completedFocusCount = 0,
    this.phaseEndsAt,
    int? remainingMs,
    int? phaseTotalMs,
    this.isPaused = false,
    this.awaitingNextPhase = false,
    this.isAlarmRinging = false,
  })  : remainingMs = remainingMs ?? 25 * 60000,
        phaseTotalMs = phaseTotalMs ?? 25 * 60000;

  factory PomodoroState.initial({PomodoroConfig config = const PomodoroConfig()}) {
    final normalized = config.normalized();
    final focusMs = normalized.focusMinutes * 60000;
    return PomodoroState(
      config: normalized,
      phase: PomodoroPhase.idle,
      currentCycle: 1,
      completedFocusCount: 0,
      remainingMs: focusMs,
      phaseTotalMs: focusMs,
    );
  }

  bool get isCountingDown =>
      phase != PomodoroPhase.idle && !isPaused && !awaitingNextPhase;

  bool get isBreakPhase =>
      phase == PomodoroPhase.shortBreak || phase == PomodoroPhase.longBreak;

  PomodoroState copyWith({
    PomodoroConfig? config,
    PomodoroPhase? phase,
    int? currentCycle,
    int? completedFocusCount,
    DateTime? phaseEndsAt,
    bool clearPhaseEndsAt = false,
    int? remainingMs,
    int? phaseTotalMs,
    bool? isPaused,
    bool? awaitingNextPhase,
    bool? isAlarmRinging,
  }) {
    return PomodoroState(
      config: config ?? this.config,
      phase: phase ?? this.phase,
      currentCycle: currentCycle ?? this.currentCycle,
      completedFocusCount: completedFocusCount ?? this.completedFocusCount,
      phaseEndsAt: clearPhaseEndsAt ? null : (phaseEndsAt ?? this.phaseEndsAt),
      remainingMs: remainingMs ?? this.remainingMs,
      phaseTotalMs: phaseTotalMs ?? this.phaseTotalMs,
      isPaused: isPaused ?? this.isPaused,
      awaitingNextPhase: awaitingNextPhase ?? this.awaitingNextPhase,
      isAlarmRinging: isAlarmRinging ?? this.isAlarmRinging,
    );
  }
}
