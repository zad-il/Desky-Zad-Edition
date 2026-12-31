import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class AlarmSoundOption {
  final String id;
  final String label;
  final String? path;

  const AlarmSoundOption({
    required this.id,
    required this.label,
    this.path,
  });

  static const AlarmSoundOption defaultOption = AlarmSoundOption(
    id: 'default',
    label: 'Windows Alarm',
    path: null,
  );

  static const AlarmSoundOption muteOption = AlarmSoundOption(
    id: 'mute',
    label: 'Muted',
    path: null,
  );
}

String resolveAlarmSoundLabel(
  String soundSetting, [
  List<AlarmSoundOption> sounds = const [],
]) {
  if (soundSetting == 'mute') return 'Muted';
  if (soundSetting.isEmpty || soundSetting == 'default') {
    return 'Windows Alarm';
  }
  for (final option in sounds) {
    if (option.id == soundSetting || option.path == soundSetting) {
      return option.label;
    }
  }
  final normalized = soundSetting.replaceAll('/', '\\');
  final fileName = normalized.split('\\').last;
  if (fileName.toLowerCase().endsWith('.wav') && fileName.length > 4) {
    return fileName.substring(0, fileName.length - 4);
  }
  return fileName.isEmpty ? 'Windows Alarm' : fileName;
}

class WindowsAlertService {
  static const MethodChannel _channel = MethodChannel('desky/windows_alerts');

  bool _handlerBound = false;
  bool _isAlarmActive = false;
  bool _isFlashing = false;
  VoidCallback? _activeOnFinished;
  List<AlarmSoundOption>? _cachedSounds;
  int _playRequestId = 0;

  bool get isAlarmActive => _isAlarmActive;
  bool get isFlashing => _isFlashing;

  void markWindowFocused() {
    _isFlashing = false;
  }

  void _ensureHandlerBound() {
    if (_handlerBound) return;
    _handlerBound = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onAlarmFinished') {
        final callback = _activeOnFinished;
        _activeOnFinished = null;
        if (callback != null) {
          callback();
        } else {
          _isAlarmActive = false;
        }
      }
      return null;
    });
  }

  Future<List<AlarmSoundOption>> listAvailableSounds() async {
    if (!Platform.isWindows) return const [];
    final cached = _cachedSounds;
    if (cached != null) return List<AlarmSoundOption>.from(cached);
    try {
      final raw = await _channel.invokeMethod<List<dynamic>>('listAlarmSounds');
      if (raw == null) return const [];
      final options = <AlarmSoundOption>[];
      for (final entry in raw) {
        if (entry is Map) {
          final name = entry['name']?.toString().trim() ?? '';
          final path = entry['path']?.toString().trim() ?? '';
          if (name.isNotEmpty && path.isNotEmpty) {
            options.add(AlarmSoundOption(id: path, label: name, path: path));
          }
        }
      }
      _cachedSounds = List<AlarmSoundOption>.unmodifiable(options);
      return List<AlarmSoundOption>.from(options);
    } catch (_) {
      return const [];
    }
  }

  Future<void> playAlarm({
    required String soundSetting,
    required int repeatCount,
    VoidCallback? onFinished,
  }) async {
    final requestId = ++_playRequestId;
    if (soundSetting == 'mute' || !Platform.isWindows) {
      _activeOnFinished = null;
      if (_isAlarmActive) {
        _isAlarmActive = false;
        if (Platform.isWindows) {
          try {
            await _channel.invokeMethod<bool>('stopAlarm');
          } catch (_) {}
        }
      }
      if (requestId == _playRequestId) {
        onFinished?.call();
      }
      return;
    }

    String? resolvedPath;
    if (soundSetting.isEmpty || soundSetting == 'default') {
      final sounds = await listAvailableSounds();
      if (requestId != _playRequestId) return;
      AlarmSoundOption? picked;
      for (final option in sounds) {
        if (option.path?.toLowerCase().endsWith('\\alarm01.wav') ?? false) {
          picked = option;
          break;
        }
      }
      picked ??= sounds.isNotEmpty ? sounds.first : null;
      resolvedPath = picked?.path;
    } else {
      resolvedPath = soundSetting;
    }

    if (requestId != _playRequestId) return;
    final clampedRepeat = repeatCount.clamp(1, 5).toInt();
    _ensureHandlerBound();
    _activeOnFinished = () {
      if (requestId != _playRequestId) return;
      _isAlarmActive = false;
      onFinished?.call();
    };
    _isAlarmActive = true;
    try {
      await _channel.invokeMethod<bool>('playAlarm', {
        'path': resolvedPath,
        'repeat': clampedRepeat,
        'fallbackBeep': true,
      });
    } catch (_) {
      if (requestId != _playRequestId) return;
      _isAlarmActive = false;
      final callback = _activeOnFinished;
      _activeOnFinished = null;
      callback?.call();
    }
  }

  Future<void> stopAlarm() async {
    _playRequestId++;
    _activeOnFinished = null;
    if (!_isAlarmActive) return;
    _isAlarmActive = false;
    if (!Platform.isWindows) return;
    try {
      await _channel.invokeMethod<bool>('stopAlarm');
    } catch (_) {}
  }

  Future<void> flashTaskbar() async {
    if (!Platform.isWindows) return;
    _isFlashing = true;
    try {
      await _channel.invokeMethod<bool>('flashTaskbar');
    } catch (_) {
      _isFlashing = false;
    }
  }

  Future<void> stopFlash() async {
    if (!_isFlashing) return;
    _isFlashing = false;
    if (!Platform.isWindows) return;
    try {
      await _channel.invokeMethod<bool>('stopFlash');
    } catch (_) {}
  }
}

final windowsAlertServiceProvider = Provider<WindowsAlertService>((ref) {
  return WindowsAlertService();
});
