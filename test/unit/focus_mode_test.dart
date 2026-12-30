import 'package:desky/features/timer/focus_mode_notifier.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Focus Mode Desktop Tests', () {
    test('FocusModeNotifier initial state has all modes disabled', () {
      final notifier = FocusModeNotifier();

      expect(notifier.state.isMiniPlayer, false);
      expect(notifier.state.isFullscreen, false);
    });

    test('toggleMiniPlayer toggles standalone mini player state', () async {
      final notifier = FocusModeNotifier();

      await notifier.toggleMiniPlayer();
      expect(notifier.state.isMiniPlayer, true);

      await notifier.toggleMiniPlayer();
      expect(notifier.state.isMiniPlayer, false);
    });

    test('exitFocusModes restores default desktop state', () async {
      final notifier = FocusModeNotifier();

      await notifier.toggleMiniPlayer();
      await notifier.toggleFullscreen();
      expect(notifier.state.isMiniPlayer, true);
      expect(notifier.state.isFullscreen, true);

      await notifier.exitFocusModes();
      expect(notifier.state.isMiniPlayer, false);
      expect(notifier.state.isFullscreen, false);
    });
  });
}
