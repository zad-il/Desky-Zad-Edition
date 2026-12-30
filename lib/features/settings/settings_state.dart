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
  final bool discordRpcEnabled;
  final bool obsOverlayMode;
  final bool classicYptLook;
  final double classicUiScale;
  final String timerBackground;
  final String? timerBackgroundImagePath;
  final String? timerBackgroundVideoPath;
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
    this.discordRpcEnabled = true,
    this.obsOverlayMode = false,
    this.classicYptLook = false,
    this.classicUiScale = 1.0,
    this.timerBackground = timerBackgroundTheme,
    this.timerBackgroundImagePath,
    this.timerBackgroundVideoPath,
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
    bool? discordRpcEnabled,
    bool? obsOverlayMode,
    bool? classicYptLook,
    double? classicUiScale,
    String? timerBackground,
    String? timerBackgroundImagePath,
    bool clearTimerBackgroundImagePath = false,
    String? timerBackgroundVideoPath,
    bool clearTimerBackgroundVideoPath = false,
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
      discordRpcEnabled: discordRpcEnabled ?? this.discordRpcEnabled,
      obsOverlayMode: obsOverlayMode ?? this.obsOverlayMode,
      classicYptLook: classicYptLook ?? this.classicYptLook,
      classicUiScale: classicUiScale ?? this.classicUiScale,
      timerBackground: normalizeTimerBackground(
        timerBackground ?? this.timerBackground,
      ),
      timerBackgroundImagePath: clearTimerBackgroundImagePath
          ? null
          : (timerBackgroundImagePath ?? this.timerBackgroundImagePath),
      timerBackgroundVideoPath: clearTimerBackgroundVideoPath
          ? null
          : (timerBackgroundVideoPath ?? this.timerBackgroundVideoPath),
      timerFont: normalizeTimerFont(timerFont ?? this.timerFont),
    );
  }
}
