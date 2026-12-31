import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Tracks whether the desktop window is currently minimized, hidden, or paused.
final appInBackgroundProvider = StateProvider<bool>((ref) => false);
