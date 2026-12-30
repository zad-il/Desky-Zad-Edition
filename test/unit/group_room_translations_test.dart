import 'package:flutter_test/flutter_test.dart';
import 'package:desky/core/localization/app_translation.dart';

void main() {
  group('Group Room and Theme Translation Fallbacks Tests', () {
    test('resolves room tabs and header in English', () {
      final tEn = AppTranslation(languageCode: 'en');

      expect(tEn.tr('studying_now'), equals('Studying Now'));
      expect(tEn.tr('group_chat'), equals('Group Chat'));
      expect(tEn.tr('weekly_ranking'), equals('Leaderboard'));
      expect(tEn.tr('resting_inactive'), equals('Resting / Inactive'));
      expect(tEn.tr('group_rank_total_time'), equals('Total time'));
      expect(tEn.tr('day'), equals('day'));
    });

    test('resting does not resolve to Break (study_rest_label decoupled)', () {
      final tEn = AppTranslation(languageCode: 'en');
      expect(tEn.tr('resting'), isNot(equals('Break')));
      expect(tEn.tr('resting'), anyOf(equals('Resting'), equals('Rest')));
    });

    test('goal does not resolve to Total time', () {
      final tEn = AppTranslation(languageCode: 'en');
      expect(tEn.tr('goal'), isNot(equals('Total time')));
    });

    test('resolves chat action keys in English', () {
      final tEn = AppTranslation(languageCode: 'en');

      expect(tEn.tr('attach_image'), equals('Attach Image'));
      expect(tEn.tr('stickers'), equals('Stickers'));
      expect(tEn.tr('type_message'), equals('Type a message...'));
      expect(tEn.tr('no_records'), equals('No records found for this period.'));
    });

    test('resolves theme keys in English', () {
      final tEn = AppTranslation(languageCode: 'en');

      expect(tEn.tr('theme_appearance'), equals('Appearance & Theme'));
      expect(tEn.tr('theme_amoled_lilac'), contains('Soft Lilac'));
      expect(tEn.tr('theme_midnight_navy'), equals('Midnight Navy'));
      expect(tEn.tr('theme_cyberpunk'), equals('Synth Twilight'));
      expect(tEn.tr('theme_forest_emerald'), equals('Forest Emerald'));
      expect(tEn.tr('theme_sunset_amber'), equals('Sunset Amber'));
      expect(tEn.tr('theme_sakura_pastel'), equals('Dusk Rose'));
      expect(tEn.tr('theme_warm_graphite'), equals('Warm Graphite'));
      expect(tEn.tr('theme_warm_parchment'), equals('Warm Parchment'));
      expect(tEn.tr('theme_sage_linen'), equals('Sage Linen'));
      expect(tEn.tr('theme_active_badge'), equals('Active'));
    });
  });
}
