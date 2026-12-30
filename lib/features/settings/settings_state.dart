import '../../data/models/category_model.dart';
import '../../data/models/country_model.dart';
import '../../data/repositories/settings_repository.dart';
import '../../core/theme/timer_appearance.dart';

class SettingsState {
  final CountryModel selectedCountry;
  final String selectedLanguage;
  final List<CountryModel> availableCountries;
  final List<CategoryModel> countryCategories;
  final bool isLoadingCountries;
  final bool isLoadingCategories;
  final String? errorMessage;
  final int dayResetHour;
  final bool showRestTime;
  final bool soundEffects;
  final bool obsOverlayMode;
  final bool classicYptLook;
  final double classicUiScale;
  final String timerBackground;
  final String timerFont;

  const SettingsState({
    this.selectedCountry = SettingsRepository.defaultCountry,
    this.selectedLanguage = 'pt',
    this.availableCountries = const [],
    this.countryCategories = const [],
    this.isLoadingCountries = false,
    this.isLoadingCategories = false,
    this.errorMessage,
    this.dayResetHour = 5,
    this.showRestTime = true,
    this.soundEffects = true,
    this.obsOverlayMode = false,
    this.classicYptLook = false,
    this.classicUiScale = 1.0,
    this.timerBackground = timerBackgroundTheme,
    this.timerFont = timerFontDigital,
  });

  SettingsState copyWith({
    CountryModel? selectedCountry,
    String? selectedLanguage,
    List<CountryModel>? availableCountries,
    List<CategoryModel>? countryCategories,
    bool? isLoadingCountries,
    bool? isLoadingCategories,
    String? errorMessage,
    int? dayResetHour,
    bool? showRestTime,
    bool? soundEffects,
    bool? obsOverlayMode,
    bool? classicYptLook,
    double? classicUiScale,
    String? timerBackground,
    String? timerFont,
  }) {
    return SettingsState(
      selectedCountry: selectedCountry ?? this.selectedCountry,
      selectedLanguage: selectedLanguage ?? this.selectedLanguage,
      availableCountries: availableCountries ?? this.availableCountries,
      countryCategories: countryCategories ?? this.countryCategories,
      isLoadingCountries: isLoadingCountries ?? this.isLoadingCountries,
      isLoadingCategories: isLoadingCategories ?? this.isLoadingCategories,
      errorMessage: errorMessage,
      dayResetHour: dayResetHour ?? this.dayResetHour,
      showRestTime: showRestTime ?? this.showRestTime,
      soundEffects: soundEffects ?? this.soundEffects,
      obsOverlayMode: obsOverlayMode ?? this.obsOverlayMode,
      classicYptLook: classicYptLook ?? this.classicYptLook,
      classicUiScale: classicUiScale ?? this.classicUiScale,
      timerBackground: normalizeTimerBackground(
        timerBackground ?? this.timerBackground,
      ),
      timerFont: normalizeTimerFont(timerFont ?? this.timerFont),
    );
  }
}
