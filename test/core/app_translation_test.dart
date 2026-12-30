import 'package:flutter_test/flutter_test.dart';
import 'package:desky/core/localization/app_translation.dart';

void main() {
  group('AppTranslation Comprehensive Tests', () {
    test('Translates Focus Mode keys across languages', () {
      final en = const AppTranslation(languageCode: 'en');
      expect(en.tr('exit_focus'), 'Exit Focus');
      expect(en.tr('focus_mode'), 'Focus Mode & Blocker');
    });

    test('Translates Manual Study Log keys', () {
      final en = const AppTranslation(languageCode: 'en');
      expect(en.tr('manual_study_record'), 'Manual Study Record');
      expect(en.tr('invalid_time_range'), 'End time must be after start time.');
    });

    test('Translates Pomodoro keys', () {
      final en = const AppTranslation(languageCode: 'en');
      expect(en.tr('pomodoro_settings'), 'Pomodoro Settings');
      expect(en.tr('cycles_to_long_break'), 'Cycles until Long Break');
    });

    test('Translates Planner & Todo keys', () {
      final en = const AppTranslation(languageCode: 'en');
      expect(en.tr('repeat_multiple_days'), 'Repeat on multiple days');
      expect(en.tr('day_mon_short'), 'Mon');
    });

    test('Translates Rankings, Heatmap & Calendar keys', () {
      final en = const AppTranslation(languageCode: 'en');
      expect(en.tr('heatmap_title'), 'Study Heatmap (24h x 30d)');
      expect(en.tr('presence_calendar'), 'Attendance Calendar');
      expect(en.tr('my_category'), 'My Category');
      expect(en.tr('region'), 'Region / Country');
    });

    test('Translates Flashcards keys', () {
      final en = const AppTranslation(languageCode: 'en');
      expect(en.tr('new_flashcard'), 'New Flashcard');
      expect(en.tr('card_front'), 'Front (Question or Term)');
      expect(en.tr('card_back'), 'Back (Answer or Definition)');
    });

    test('Translates Avatars and Live Study keys', () {
      final en = const AppTranslation(languageCode: 'en');
      expect(en.tr('my_avatars'), 'My Avatars');
      expect(en.tr('no_avatars'), 'No avatars found.');
      expect(en.tr('no_studicons'), 'No avatars found.');
      expect(en.tr('default_avatar'), 'Default Avatar');
      expect(en.tr('group_avatar'), 'Group Avatar');
      expect(en.tr('equipped'), 'Equipped');
      expect(en.tr('equip'), 'Equip');
      expect(en.tr('live_study'), 'Live Study');
      expect(en.tr('cam_study'), 'Live Study');
    });

    test('Translates Login subtitle and Google keys', () {
      final en = const AppTranslation(languageCode: 'en');
      expect(en.tr('login_subtitle'), 'Enter your credentials to continue');
      expect(en.tr('continue_with_google'), 'Continue with Google');
    });

    test('Translates Timelapse keys', () {
      final en = const AppTranslation(languageCode: 'en');
      expect(en.tr('timelapse_gallery'), 'Timelapse Gallery');
    });

    test('Translates Profile keys', () {
      final en = const AppTranslation(languageCode: 'en');
      expect(en.tr('edit_nickname'), 'Change Nickname');
      expect(en.tr('edit_status_msg'), 'Change Status Message');
      expect(en.tr('delete_account'), 'Delete My Account');
    });

    test('Translates legal, deck, challenge and rank keys in English', () {
      final en = const AppTranslation(languageCode: 'en');
      expect(en.tr('flashcard_desc'), 'Create decks and add cards to accelerate your studies.');
      expect(en.tr('cards'), 'cards');
      expect(en.tr('new_deck'), 'New Flashcard Deck');
      expect(en.tr('deck_title'), 'Deck Title');
      expect(en.tr('card_front'), 'Front (Question or Term)');
      expect(en.tr('pdf_reader_title'), 'PDF Reader');
      expect(en.tr('pdf_reader_empty_title'), 'PDF Reader (Materials & Books)');
      expect(en.tr('challenges'), 'Challenges');
      expect(en.tr('no_my_challenges'), "You haven't joined any challenges yet.");
      expect(en.tr('do_checkin'), 'Do Check-in');
      expect(en.tr('drawer_settings_pallo_terms_title'), 'Terms of Service');
      expect(en.tr('terms_sec1_title'), '1. Acceptance of Terms');
      expect(en.tr('privacy_sec1_title'), '1. Information We Collect');
      expect(en.tr('faq_title'), 'Help & FAQ');
      expect(en.tr('faq_q1_title'), 'How does the Stopwatch and Pomodoro mode work?');
      expect(en.tr('legal_disclaimer'), contains('Desky is an independent third-party client'));
      expect(en.tr('my_position'), 'My Rank');
    });
  });
}
