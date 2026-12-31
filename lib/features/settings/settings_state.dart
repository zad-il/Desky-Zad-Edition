import '../../data/models/category_model.dart';
import '../../data/models/country_model.dart';
import '../../data/repositories/settings_repository.dart';

class SettingsState {
  final CountryModel selectedCountry;
  final List<CountryModel> availableCountries;
  final List<CategoryModel> countryCategories;
  final bool isLoadingCountries;
  final bool isLoadingCategories;
  final String? errorMessage;
  final int dayResetHour;
  final bool showRestTime;
  final String appFont;
  final String alarmSound;
  final int alarmRepeatCount;

  const SettingsState({
    this.selectedCountry = SettingsRepository.defaultCountry,
    this.availableCountries = const [],
    this.countryCategories = const [],
    this.isLoadingCountries = false,
    this.isLoadingCategories = false,
    this.errorMessage,
    this.dayResetHour = 5,
    this.showRestTime = true,
    this.appFont = '',
    this.alarmSound = 'default',
    this.alarmRepeatCount = 3,
  });

  SettingsState copyWith({
    CountryModel? selectedCountry,
    List<CountryModel>? availableCountries,
    List<CategoryModel>? countryCategories,
    bool? isLoadingCountries,
    bool? isLoadingCategories,
    String? errorMessage,
    int? dayResetHour,
    bool? showRestTime,
    String? appFont,
    String? alarmSound,
    int? alarmRepeatCount,
  }) {
    return SettingsState(
      selectedCountry: selectedCountry ?? this.selectedCountry,
      availableCountries: availableCountries ?? this.availableCountries,
      countryCategories: countryCategories ?? this.countryCategories,
      isLoadingCountries: isLoadingCountries ?? this.isLoadingCountries,
      isLoadingCategories: isLoadingCategories ?? this.isLoadingCategories,
      errorMessage: errorMessage,
      dayResetHour: dayResetHour ?? this.dayResetHour,
      showRestTime: showRestTime ?? this.showRestTime,
      appFont: appFont ?? this.appFont,
      alarmSound: alarmSound ?? this.alarmSound,
      alarmRepeatCount: alarmRepeatCount ?? this.alarmRepeatCount,
    );
  }
}
