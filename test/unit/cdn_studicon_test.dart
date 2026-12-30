import 'package:desky/core/cdn/cdn_resolver.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CDN Studicon Pose Matrix Tests', () {
    test('All poses in StudiconPose generate valid CDN URLs', () {
      expect(
        CdnResolver.studiconUrl(354, StudiconPose.sweat3),
        'https://alicdn.tgclab.com/sc.v2/354/sweat3.png',
      );
      expect(
        CdnResolver.studiconUrl(354, StudiconPose.ignite2),
        'https://alicdn.tgclab.com/sc.v2/354/ignite2.png',
      );
      expect(
        CdnResolver.studiconUrl(354, StudiconPose.smoke2),
        'https://alicdn.tgclab.com/sc.v2/354/smoke2.png',
      );
      expect(
        CdnResolver.studiconUrl(354, StudiconPose.explosion1),
        'https://alicdn.tgclab.com/sc.v2/354/explosion1.png',
      );
    });

    test('Negative and zero IDs correctly fallback to -1 in CDN', () {
      expect(
        CdnResolver.studiconUrl(-1, StudiconPose.normal1),
        'https://alicdn.tgclab.com/sc.v2/-1/normal1.png',
      );
      expect(
        CdnResolver.studiconUrl(0, StudiconPose.normal1),
        'https://alicdn.tgclab.com/sc.v2/-1/normal1.png',
      );
    });

    test('userAvatarUrl resolves fire1 when daily goal is reached', () {
      final url = CdnResolver.userAvatarUrl(
        userId: 1,
        hasCustomAvatar: false,
        studiconId: 354,
        isStudying: true,
        isPaused: false,
        studyMs: 14400000,
        dailyGoalMs: 14400000,
      );
      expect(url, 'https://alicdn.tgclab.com/sc.v2/354/fire1.png');
    });
  });
}
