import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../data/models/country_model.dart';
import '../../data/repositories/settings_repository.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/study_day_helper.dart';
import 'settings_state.dart';

final sharedPreferencesProvider = Provider<SharedPreferences?>((ref) {
  return null;
});

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return SettingsRepository(prefs: prefs);
});

final settingsNotifierProvider =
    StateNotifierProvider<SettingsNotifier, SettingsState>((ref) {
  final repository = ref.watch(settingsRepositoryProvider);
  return SettingsNotifier(repository);
});

class SettingsNotifier extends StateNotifier<SettingsState> {
  final SettingsRepository _repository;
  bool _countryTouched = false;
  bool _dayResetTouched = false;
  bool _showRestTouched = false;
  bool _appFontTouched = false;
  bool _alarmSoundTouched = false;
  bool _alarmRepeatCountTouched = false;

  SettingsNotifier(this._repository)
      : super(SettingsState(
          selectedCountry: _repository.getInitialCountry(),
          dayResetHour: _repository.getInitialDayResetHour(),
          showRestTime: _repository.getInitialShowRestTime(),
          appFont: _repository.getInitialAppFont(),
          alarmSound: _repository.getInitialAlarmSound(),
          alarmRepeatCount: _repository.getInitialAlarmRepeatCount(),
        )) {
    init();
  }

  Future<void> init() async {
    try {
      final country = await _repository.getSavedCountry();
      final manualResetHour = await _repository.getDayResetHour();
      final manualOverride = await _repository.getDayResetHourManualOverride();
      final showRestTime = await _repository.getShowRestTime();
      final appFont = await _repository.getAppFont();
      final alarmSound = await _repository.getAlarmSound();
      final alarmRepeatCount = await _repository.getAlarmRepeatCount();

      if (!mounted) return;
      final resolvedCountry = _countryTouched ? state.selectedCountry : country;
      state = state.copyWith(
        selectedCountry: resolvedCountry,
        dayResetHour: _dayResetTouched
            ? state.dayResetHour
            : (manualOverride
                ? manualResetHour
                : StudyDayHelper.resetHourFor(
                    resolvedCountry, manualResetHour)),
        showRestTime: _showRestTouched ? state.showRestTime : showRestTime,
        appFont: _appFontTouched ? state.appFont : appFont,
        alarmSound: _alarmSoundTouched ? state.alarmSound : alarmSound,
        alarmRepeatCount: _alarmRepeatCountTouched
            ? state.alarmRepeatCount
            : alarmRepeatCount,
        countryCategories: SettingsRepository.defaultFallbackCategories,
        availableCountries: SettingsRepository.defaultFallbackCountries,
      );
    } catch (_) {}
  }

  Future<void> loadCountries() async {
    state = state.copyWith(isLoadingCountries: true, errorMessage: null);
    try {
      final countries = await _repository.fetchCountries();
      if (!mounted) return;
      // This list is authoritative. A country saved with an id from the old
      // offline list (telephone calling codes) makes every country-scoped
      // request — rankings, group discovery, categories — answer HTTP 500, so
      // re-resolve the selection by its ISO code and persist the correction.
      final selected =
          _authoritativeSelection(state.selectedCountry, countries);
      if (selected.id != state.selectedCountry.id) {
        await _repository.saveCountry(selected);
      }
      if (!mounted) return;
      state = state.copyWith(
        availableCountries: countries,
        selectedCountry: selected,
        isLoadingCountries: false,
      );
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(
        isLoadingCountries: false,
        errorMessage: e.toString(),
      );
    }
  }

  /// The API's own record for [selected]'s country code, or [selected] when the
  /// code is not in the list (a custom country keeps whatever it had).
  static CountryModel _authoritativeSelection(
    CountryModel selected,
    List<CountryModel> countries,
  ) {
    for (final country in countries) {
      if (country.code.toUpperCase() != selected.code.toUpperCase()) continue;
      if (country.id == selected.id) return selected;
      return CountryModel(
        id: country.id,
        name: country.name.isNotEmpty ? country.name : selected.name,
        code: selected.code,
        timezone:
            country.timezone.isNotEmpty ? country.timezone : selected.timezone,
        continent: country.continent,
        gmtOffset: country.gmtOffset ?? selected.gmtOffset,
        startGmt: country.startGmt,
        endGmt: country.endGmt,
        startTime: country.startTime ?? selected.startTime,
        multiCountries: country.multiCountries,
      );
    }
    return selected;
  }

  Future<void> loadCategories({int? countryId, String? language}) async {
    final targetCountryId = countryId ?? state.selectedCountry.id;
    final targetLang = language ?? 'en';

    state = state.copyWith(isLoadingCategories: true, errorMessage: null);
    try {
      final categories = await _repository.fetchCategoriesByCountry(
        countryId: targetCountryId,
        language: targetLang,
      );
      if (!mounted) return;
      state = state.copyWith(
        countryCategories: categories,
        isLoadingCategories: false,
      );
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(
        isLoadingCategories: false,
        errorMessage: e.toString(),
      );
    }
  }

  Future<void> selectCountry(CountryModel country) async {
    _countryTouched = true;
    final manualResetHour = await _repository.getDayResetHour();
    await _repository.saveDayResetHourManualOverride(false);
    await _repository.saveCountry(country);
    if (!mounted) return;
    state = state.copyWith(
      selectedCountry: country,
      dayResetHour: StudyDayHelper.resetHourFor(country, manualResetHour),
    );
    await loadCategories(countryId: country.id);
  }

  Future<void> setDayResetHour(int hour) async {
    _dayResetTouched = true;
    state = state.copyWith(dayResetHour: hour);
    await _repository.saveDayResetHour(hour);
    await _repository.saveDayResetHourManualOverride(true);
  }

  Future<void> toggleShowRestTime(bool value) async {
    _showRestTouched = true;
    state = state.copyWith(showRestTime: value);
    await _repository.saveShowRestTime(value);
  }

  Future<void> setAppFont(String value) async {
    final normalized = normalizeAppFont(value);
    _appFontTouched = true;
    state = state.copyWith(appFont: normalized);
    await _repository.saveAppFont(normalized);
  }

  Future<void> setAlarmSound(String value) async {
    final normalized = value.trim().isEmpty ? 'default' : value.trim();
    _alarmSoundTouched = true;
    state = state.copyWith(alarmSound: normalized);
    await _repository.saveAlarmSound(normalized);
  }

  Future<void> setAlarmRepeatCount(int value) async {
    final clamped = value.clamp(1, 5).toInt();
    _alarmRepeatCountTouched = true;
    state = state.copyWith(alarmRepeatCount: clamped);
    await _repository.saveAlarmRepeatCount(clamped);
  }
}
