import 'package:flutter_test/flutter_test.dart';
import 'package:desky/features/timer/focus_mode_notifier.dart';

void main() {
  group('FocusModeNotifier Tests', () {
    late FocusModeNotifier notifier;

    setUp(() {
      notifier = FocusModeNotifier();
    });

    test('initial state has mini player and fullscreen disabled', () {
      expect(notifier.state.isMiniPlayer, isFalse);
      expect(notifier.state.isFullscreen, isFalse);
    });

    test('toggleMiniPlayer toggles standalone mini player state', () async {
      await notifier.toggleMiniPlayer();
      expect(notifier.state.isMiniPlayer, isTrue);

      await notifier.toggleMiniPlayer();
      expect(notifier.state.isMiniPlayer, isFalse);
    });

    test('exitFocusModes resets mini player and fullscreen to false', () async {
      await notifier.toggleMiniPlayer();
      expect(notifier.state.isMiniPlayer, isTrue);

      await notifier.exitFocusModes();
      expect(notifier.state.isMiniPlayer, isFalse);
      expect(notifier.state.isFullscreen, isFalse);
    });
  });
}
