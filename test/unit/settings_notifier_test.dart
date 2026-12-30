import 'package:flutter_test/flutter_test.dart';
import 'package:desky/core/theme/app_text_styles.dart';
import 'package:desky/data/models/country_model.dart';
import 'package:desky/data/models/category_model.dart';
import 'package:desky/data/repositories/settings_repository.dart';
import 'package:desky/features/settings/settings_notifier.dart';

class MockSettingsRepository extends SettingsRepository {
  CountryModel savedCountry = const CountryModel(
    id: 23,
    name: 'Brasil',
    code: 'BR',
    timezone: 'America/Sao_Paulo',
    continent: 'South America',
  );
  int savedDayResetHour = 5;
  bool savedShowRestTime = true;
  String savedAppFont = '';

  @override
  Future<CountryModel> getSavedCountry() async => savedCountry;

  @override
  Future<int> getDayResetHour() async => savedDayResetHour;

  @override
  Future<bool> getShowRestTime() async => savedShowRestTime;

  @override
  Future<String> getAppFont() async => savedAppFont;

  @override
  Future<void> saveCountry(CountryModel country) async => savedCountry = country;

  @override
  Future<void> saveDayResetHour(int hour) async => savedDayResetHour = hour;

  @override
  Future<void> saveShowRestTime(bool value) async => savedShowRestTime = value;

  @override
  Future<void> saveAppFont(String value) async => savedAppFont = value;

  @override
  Future<List<CountryModel>> fetchCountries() async => [
    const CountryModel(
      id: 23,
      name: 'Brasil',
      code: 'BR',
      timezone: 'America/Sao_Paulo',
      continent: 'South America',
    ),
    const CountryModel(
      id: 231,
      name: 'United States',
      code: 'US',
      timezone: 'America/New_York',
      continent: 'North America',
    ),
  ];

  @override
  Future<List<CategoryModel>> fetchCategoriesByCountry({int countryId = 23, String language = 'pt'}) async => [
    const CategoryModel(id: 1, title: 'Vestibular', shortTitle: 'Vest', order: 1, section: 'geral'),
  ];
}

void main() {
  group('SettingsNotifier Tests', () {
    late MockSettingsRepository mockRepo;
    late SettingsNotifier notifier;

    setUp(() {
      mockRepo = MockSettingsRepository();
      notifier = SettingsNotifier(mockRepo);
    });

    test('selectCountry saves country and updates state', () async {
      const newCountry = CountryModel(
        id: 231,
        name: 'United States',
        code: 'US',
        timezone: 'America/New_York',
        continent: 'North America',
      );
      await notifier.selectCountry(newCountry);

      expect(notifier.state.selectedCountry.id, equals(231));
      expect(mockRepo.savedCountry.id, equals(231));
    });

    test('setDayResetHour and toggle preferences', () async {
      await notifier.setDayResetHour(4);
      expect(notifier.state.dayResetHour, 4);

      await notifier.toggleShowRestTime(false);
      expect(notifier.state.showRestTime, isFalse);

      expect(kAppFontOptions.length, equals(12));

      await notifier.setAppFont('Consolas');
      expect(notifier.state.appFont, 'Consolas');
      expect(mockRepo.savedAppFont, 'Consolas');

      await notifier.setAppFont('Candara');
      expect(notifier.state.appFont, 'Candara');
      expect(mockRepo.savedAppFont, 'Candara');

      await notifier.setAppFont('Courier New');
      expect(notifier.state.appFont, 'Courier New');
      expect(mockRepo.savedAppFont, 'Courier New');

      await notifier.setAppFont('Palatino Linotype');
      expect(notifier.state.appFont, 'Palatino Linotype');
      expect(mockRepo.savedAppFont, 'Palatino Linotype');

      await notifier.setAppFont('InvalidFont');
      expect(notifier.state.appFont, '');
      expect(mockRepo.savedAppFont, '');
    });
  });
}
