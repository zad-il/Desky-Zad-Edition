import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import '../../core/api/api_client.dart';
import '../../core/constants/api_constants.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/study_day_helper.dart';
import '../models/category_model.dart';
import '../models/country_model.dart';

class SettingsRepository {
  final ApiClient _apiClient;
  final SharedPreferences? _prefs;

  SettingsRepository({
    ApiClient? apiClient,
    SharedPreferences? prefs,
  })  : _apiClient = apiClient ?? ApiClient.shared,
        _prefs = prefs;

  static const String keyCountryId = 'selected_country_id';
  static const String keyCountryCode = 'selected_country_code';
  static const String keyCountryName = 'selected_country_name';
  static const String keyTimezone = 'selected_timezone';
  static const String keyGmtOffset = 'selected_gmt_offset';
  static const String keyStartTime = 'selected_start_time';
  static const String keyDayResetHour = 'day_reset_hour';
  static const String keyDayResetHourManualOverride =
      'day_reset_hour_manual_override';
  static const String keyShowRestTime = 'show_rest_time';
  static const String keyAppFont = 'app_font_family';
  static const String keyAlarmSound = 'alarm_sound_path';
  static const String keyAlarmRepeatCount = 'alarm_repeat_count';
  static const String keyThemePreset = 'selected_theme_preset';
  static const String keyDarkThemePreset = 'selected_dark_theme_preset';
  static const String keyLightThemePreset = 'selected_light_theme_preset';

  static const CountryModel defaultCountry = CountryModel(
    id: 23,
    name: 'BRAZIL',
    code: 'BR',
    timezone: 'America/Sao_Paulo',
    continent: 'South America',
    gmtOffset: -3,
    startTime: '5 AM',
  );

  /// YPT's own country id for each ISO code, taken from the live
  /// `/category/countries` payload.
  ///
  /// These are **not** telephone calling codes. The offline list below used to
  /// carry calling codes (Portugal 351, Japan 81, Korea 82, Spain 34, …), which
  /// the ranking, group-discovery and category endpoints reject with HTTP 500.
  /// A saved country with such an id left every country-scoped screen empty, so
  /// [getSavedCountry] repairs it by code.
  static const Map<String, int> canonicalCountryIdByCode = <String, int>{
    'AE': 57,
    'AF': 124,
    'AFR1': 137,
    'AFR2': 138,
    'AR': 52,
    'ARAB': 154,
    'AT': 101,
    'AU': 11,
    'AZ': 76,
    'BD': 47,
    'BE': 70,
    'BG': 117,
    'BN': 118,
    'BR': 23,
    'BY': 54,
    'CA': 37,
    'CAMR': 140,
    'CARB': 142,
    'CASI': 148,
    'CD': 123,
    'CH': 66,
    'CL': 62,
    'CN': 7,
    'CO': 60,
    'CZ': 112,
    'DE': 17,
    'DK': 73,
    'DZ': 63,
    'EAFR': 139,
    'ECRB': 143,
    'EG': 55,
    'ES': 16,
    'ET': 77,
    'EUR1': 144,
    'EUR2': 145,
    'EUR4': 146,
    'FI': 41,
    'FR': 14,
    'GB': 15,
    'GR': 103,
    'HK': 3,
    'ID': 34,
    'IE': 72,
    'IL': 115,
    'IN': 8,
    'IOIS': 149,
    'IQ': 59,
    'IR': 21,
    'IT': 18,
    'JM': 128,
    'JO': 108,
    'JP': 2,
    'KG': 109,
    'KH': 125,
    'KR': 1,
    'KZ': 53,
    'LA': 120,
    'LAM4': 153,
    'LAM5': 141,
    'LB': 121,
    'LK': 111,
    'LV': 114,
    'LY': 75,
    'MA': 61,
    'MELA': 151,
    'MM': 64,
    'MN': 107,
    'MX': 49,
    'MY': 20,
    'NG': 122,
    'NL': 45,
    'NO': 40,
    'NP': 65,
    'NZ': 19,
    'OM': 119,
    'PACI': 150,
    'PE': 50,
    'PG': 126,
    'PH': 44,
    'PK': 46,
    'PL': 67,
    'POLY': 152,
    'PT': 104,
    'PY': 51,
    'QA': 106,
    'RO': 102,
    'RS': 110,
    'RU': 6,
    'SA': 58,
    'SE': 68,
    'SG': 4,
    'SSEU': 147,
    'SY': 116,
    'TH': 27,
    'TL': 129,
    'TN': 113,
    'TR': 22,
    'TW': 10,
    'UA': 69,
    'US': 12,
    'UY': 127,
    'UZ': 105,
    'VN': 5,
    'WAFR': 130,
    'ZA': 56,
  };

  /// The country with the API's id for its code; unchanged when the code is not
  /// in [canonicalCountryIdByCode] (a custom country keeps whatever it had).
  static CountryModel withCanonicalCountryId(CountryModel country) {
    final canonical = canonicalCountryIdByCode[country.code.toUpperCase()];
    if (canonical == null || canonical == country.id) return country;
    return CountryModel(
      id: canonical,
      name: country.name,
      code: country.code,
      timezone: country.timezone,
      continent: country.continent,
      gmtOffset: country.gmtOffset,
      startGmt: country.startGmt,
      endGmt: country.endGmt,
      startTime: country.startTime,
      multiCountries: country.multiCountries,
    );
  }

  static const List<CountryModel> defaultFallbackCountries = [
    CountryModel(
        id: 23,
        name: 'BRAZIL',
        code: 'BR',
        timezone: 'America/Sao_Paulo',
        continent: 'South America'),
    CountryModel(
        id: 12,
        name: 'UNITED STATES',
        code: 'US',
        timezone: 'America/New_York',
        continent: 'North America'),
    CountryModel(
        id: 1,
        name: 'SOUTH KOREA',
        code: 'KR',
        timezone: 'Asia/Seoul',
        continent: 'Asia'),
    CountryModel(
        id: 2,
        name: 'JAPAN',
        code: 'JP',
        timezone: 'Asia/Tokyo',
        continent: 'Asia'),
    CountryModel(
        id: 7,
        name: 'CHINA',
        code: 'CN',
        timezone: 'Asia/Shanghai',
        continent: 'Asia'),
    CountryModel(
        id: 15,
        name: 'UNITED KINGDOM',
        code: 'GB',
        timezone: 'Europe/London',
        continent: 'Europe'),
    CountryModel(
        id: 104,
        name: 'PORTUGAL',
        code: 'PT',
        timezone: 'Europe/Lisbon',
        continent: 'Europe'),
    CountryModel(
        id: 16,
        name: 'SPAIN',
        code: 'ES',
        timezone: 'Europe/Madrid',
        continent: 'Europe'),
    CountryModel(
        id: 14,
        name: 'FRANCE',
        code: 'FR',
        timezone: 'Europe/Paris',
        continent: 'Europe'),
    CountryModel(
        id: 17,
        name: 'GERMANY',
        code: 'DE',
        timezone: 'Europe/Berlin',
        continent: 'Europe'),
    CountryModel(
        id: 18,
        name: 'ITALY',
        code: 'IT',
        timezone: 'Europe/Rome',
        continent: 'Europe'),
    CountryModel(
        id: 37,
        name: 'CANADA',
        code: 'CA',
        timezone: 'America/Toronto',
        continent: 'North America'),
    CountryModel(
        id: 49,
        name: 'MEXICO',
        code: 'MX',
        timezone: 'America/Mexico_City',
        continent: 'North America'),
    CountryModel(
        id: 52,
        name: 'ARGENTINA',
        code: 'AR',
        timezone: 'America/Argentina/Buenos_Aires',
        continent: 'South America'),
    CountryModel(
        id: 62,
        name: 'CHILE',
        code: 'CL',
        timezone: 'America/Santiago',
        continent: 'South America'),
    CountryModel(
        id: 60,
        name: 'COLOMBIA',
        code: 'CO',
        timezone: 'America/Bogota',
        continent: 'South America'),
    CountryModel(
        id: 50,
        name: 'PERU',
        code: 'PE',
        timezone: 'America/Lima',
        continent: 'South America'),
    CountryModel(
        id: 11,
        name: 'AUSTRALIA',
        code: 'AU',
        timezone: 'Australia/Sydney',
        continent: 'Oceania'),
    CountryModel(
        id: 8,
        name: 'INDIA',
        code: 'IN',
        timezone: 'Asia/Kolkata',
        continent: 'Asia'),
    CountryModel(
        id: 34,
        name: 'INDONESIA',
        code: 'ID',
        timezone: 'Asia/Jakarta',
        continent: 'Asia'),
    CountryModel(
        id: 5,
        name: 'VIETNAM',
        code: 'VN',
        timezone: 'Asia/Ho_Chi_Minh',
        continent: 'Asia'),
    CountryModel(
        id: 44,
        name: 'PHILIPPINES',
        code: 'PH',
        timezone: 'Asia/Manila',
        continent: 'Asia'),
    CountryModel(
        id: 22,
        name: 'TURKEY',
        code: 'TR',
        timezone: 'Europe/Istanbul',
        continent: 'Europe'),
    CountryModel(
        id: 6,
        name: 'RUSSIA',
        code: 'RU',
        timezone: 'Europe/Moscow',
        continent: 'Europe'),
    CountryModel(
        id: 58,
        name: 'SAUDI ARABIA',
        code: 'SA',
        timezone: 'Asia/Riyadh',
        continent: 'Middle East'),
    CountryModel(
        id: 57,
        name: 'UNITED ARAB EMIRATES',
        code: 'AE',
        timezone: 'Asia/Dubai',
        continent: 'Middle East'),
    CountryModel(
        id: 55,
        name: 'EGYPT',
        code: 'EG',
        timezone: 'Africa/Cairo',
        continent: 'Africa'),
    CountryModel(
        id: 56,
        name: 'SOUTH AFRICA',
        code: 'ZA',
        timezone: 'Africa/Johannesburg',
        continent: 'Africa'),
    CountryModel(
        id: 122,
        name: 'NIGERIA',
        code: 'NG',
        timezone: 'Africa/Lagos',
        continent: 'Africa'),
    CountryModel(
        id: 53,
        name: 'KAZAKHSTAN',
        code: 'KZ',
        timezone: 'Asia/Almaty',
        continent: 'Central Asia'),
  ];

  Future<List<CountryModel>> fetchCountries() async {
    try {
      final response = await _apiClient.get(
        '/category/countries',
        baseUrl: ApiConstants.metadataCdnUrl,
      );
      final data = response.data;
      if (data is Map<String, dynamic> &&
          data['s'] == true &&
          data['cs'] is List) {
        final list = (data['cs'] as List)
            .map((e) => CountryModel.fromJson(e as Map<String, dynamic>))
            .toList();
        if (list.isNotEmpty) {
          await _cacheCountries(list);
          return list;
        }
      }
    } catch (_) {}

    try {
      final response = await _apiClient.get(
        '/category/countries',
        baseUrl: ApiConstants.baseUrl,
      );
      final data = response.data;
      if (data is Map<String, dynamic> &&
          data['s'] == true &&
          data['cs'] is List) {
        final list = (data['cs'] as List)
            .map((e) => CountryModel.fromJson(e as Map<String, dynamic>))
            .toList();
        if (list.isNotEmpty) {
          await _cacheCountries(list);
          return list;
        }
      }
    } catch (_) {}

    // The bundled list is a small subset (it has no Iran, for one), so a device
    // that cannot reach the endpoint used to lose most countries entirely. Use
    // the last complete list we saw before falling back to the subset.
    final cached = await _cachedCountries();
    if (cached != null && cached.isNotEmpty) return cached;

    return defaultFallbackCountries;
  }

  static const String keyCountriesCache = 'countries_cache_v1';

  Future<void> _cacheCountries(List<CountryModel> countries) async {
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      await prefs.setString(
        keyCountriesCache,
        jsonEncode(countries.map((c) => c.toJson()).toList()),
      );
    } catch (_) {}
  }

  Future<List<CountryModel>?> _cachedCountries() async {
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      final raw = prefs.getString(keyCountriesCache);
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! List) return null;
      return decoded
          .whereType<Map>()
          .map((e) => CountryModel.fromJson(Map<String, dynamic>.from(e)))
          .where((c) => c.id > 0 && c.code.isNotEmpty)
          .toList();
    } catch (_) {
      return null;
    }
  }

  static const List<CategoryModel> defaultFallbackCategories = [
    CategoryModel(
        id: 198,
        title: 'Elementary School I',
        shortTitle: 'ES1',
        order: 1,
        section: 'Students'),
    CategoryModel(
        id: 199,
        title: 'Elementary School II',
        shortTitle: 'ES2',
        order: 2,
        section: 'Students'),
    CategoryModel(
        id: 432,
        title: 'High School - Year 1',
        shortTitle: 'HS1',
        order: 3,
        section: 'Students'),
    CategoryModel(
        id: 433,
        title: 'High School - Year 2',
        shortTitle: 'HS2',
        order: 4,
        section: 'Students'),
    CategoryModel(
        id: 200,
        title: 'High School - Year 3 (Entrance Exams)',
        shortTitle: 'HS3',
        order: 11,
        section: 'Students'),
    CategoryModel(
        id: 434,
        title: 'High School - Year 3 (STEM Track)',
        shortTitle: 'HS3-STEM',
        order: 11,
        section: 'Students'),
    CategoryModel(
        id: 435,
        title: 'Gap Year - Entrance Exams',
        shortTitle: 'GAP',
        order: 12,
        section: 'Students'),
    CategoryModel(
        id: 436,
        title: 'Gap Year - STEM Track',
        shortTitle: 'GAP-STEM',
        order: 13,
        section: 'Students'),
    CategoryModel(
        id: 201,
        title: 'Undergraduate Student',
        shortTitle: 'Undergrad',
        order: 21,
        section: 'University & Career'),
    CategoryModel(
        id: 438,
        title: 'Graduate Student',
        shortTitle: 'Graduate',
        order: 22,
        section: 'University & Career'),
    CategoryModel(
        id: 439,
        title: 'Civil Service Exams',
        shortTitle: 'Civil',
        order: 31,
        section: 'Public Exams'),
    CategoryModel(
        id: 440,
        title: 'Teaching Exams',
        shortTitle: 'Teaching',
        order: 32,
        section: 'Public Exams'),
    CategoryModel(
        id: 441,
        title: 'Bar Exam',
        shortTitle: 'Bar',
        order: 41,
        section: 'Professional Exams'),
    CategoryModel(
        id: 442,
        title: 'Accounting Exam',
        shortTitle: 'CPA',
        order: 42,
        section: 'Professional Exams'),
    CategoryModel(
        id: 202,
        title: 'Language Learning',
        shortTitle: 'Languages',
        order: 52,
        section: 'Other'),
    CategoryModel(
        id: 443,
        title: 'Reading',
        shortTitle: 'Reading',
        order: 53,
        section: 'Other'),
    CategoryModel(
        id: 444,
        title: 'Certification Prep',
        shortTitle: 'Cert',
        order: 54,
        section: 'Other'),
    CategoryModel(
        id: 203,
        title: 'Other',
        shortTitle: 'Other',
        order: 55,
        section: 'Other'),
  ];

  Future<List<CategoryModel>> fetchCategoriesByCountry({
    required int countryId,
    required String language,
  }) async {
    try {
      final response = await _apiClient.get(
        '/category/category-by-country',
        baseUrl: ApiConstants.metadataCdnUrl,
        queryParameters: {
          'country_id': countryId,
          'countryID': countryId,
          'language': language,
          'lang': language,
        },
      );
      final data = response.data;
      if (data is Map<String, dynamic> &&
          data['s'] == true &&
          data['cs'] is List) {
        final list = (data['cs'] as List)
            .map((e) => CategoryModel.fromJson(e as Map<String, dynamic>))
            .toList();
        if (list.isNotEmpty) return list;
      }
    } catch (_) {
      try {
        final response = await _apiClient.get(
          '/category/category-by-country',
          baseUrl: ApiConstants.baseUrl,
          queryParameters: {
            'country_id': countryId,
            'countryID': countryId,
            'language': language,
            'lang': language,
          },
        );
        final data = response.data;
        if (data is Map<String, dynamic> &&
            data['s'] == true &&
            data['cs'] is List) {
          final list = (data['cs'] as List)
              .map((e) => CategoryModel.fromJson(e as Map<String, dynamic>))
              .toList();
          if (list.isNotEmpty) return list;
        }
      } catch (_) {}
    }
    return defaultFallbackCategories;
  }

  ({CountryModel country, bool needsMigration}) _countryFromPrefs(
    SharedPreferences prefs,
  ) {
    final id = prefs.getInt(keyCountryId);
    if (id == null) return (country: defaultCountry, needsMigration: false);

    final code = prefs.getString(keyCountryCode) ?? defaultCountry.code;
    // Repair an id saved from the old calling-code list: a country-scoped
    // request (rankings, group discovery, categories) answers HTTP 500 with
    // it, which surfaced as empty screens. The code is authoritative.
    final canonicalId = canonicalCountryIdByCode[code.toUpperCase()] ?? id;

    final country = CountryModel(
      id: canonicalId,
      name: prefs.getString(keyCountryName) ?? defaultCountry.name,
      code: code,
      timezone: prefs.getString(keyTimezone) ?? defaultCountry.timezone,
      continent: '',
      gmtOffset: prefs.getDouble(keyGmtOffset) ??
          (canonicalId == defaultCountry.id
              ? defaultCountry.gmtOffset
              : null),
      startTime: prefs.getString(keyStartTime) ??
          (canonicalId == defaultCountry.id
              ? defaultCountry.startTime
              : null),
    );
    return (country: country, needsMigration: canonicalId != id);
  }

  CountryModel getInitialCountry() {
    final prefs = _prefs;
    if (prefs == null) return defaultCountry;
    try {
      return _countryFromPrefs(prefs).country;
    } catch (_) {
      return defaultCountry;
    }
  }

  Future<CountryModel> getSavedCountry() async {
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      final resolved = _countryFromPrefs(prefs);
      // Persist the migration once so every later read is already correct.
      if (resolved.needsMigration) await saveCountry(resolved.country);
      return resolved.country;
    } catch (_) {
      return defaultCountry;
    }
  }

  Future<void> saveCountry(CountryModel country) async {
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      await prefs.setInt(keyCountryId, country.id);
      await prefs.setString(keyCountryName, country.name);
      await prefs.setString(keyCountryCode, country.code);
      await prefs.setString(keyTimezone, country.timezone);
      if (country.gmtOffset != null) {
        await prefs.setDouble(keyGmtOffset, country.gmtOffset!);
      } else {
        await prefs.remove(keyGmtOffset);
      }
      if (country.startTime != null) {
        await prefs.setString(keyStartTime, country.startTime!);
      } else {
        await prefs.remove(keyStartTime);
      }
    } catch (_) {}
  }

  int getInitialDayResetHour() {
    final prefs = _prefs;
    if (prefs == null) return 5;
    try {
      final manualHour = prefs.getInt(keyDayResetHour) ?? 5;
      final hasOverride = prefs.getBool(keyDayResetHourManualOverride) ?? false;
      if (hasOverride) return manualHour;
      return StudyDayHelper.resetHourFor(getInitialCountry(), manualHour);
    } catch (_) {
      return 5;
    }
  }

  bool getInitialDayResetHourManualOverride() {
    try {
      return _prefs?.getBool(keyDayResetHourManualOverride) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> getDayResetHourManualOverride() async {
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      return prefs.getBool(keyDayResetHourManualOverride) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> saveDayResetHourManualOverride(bool value) async {
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      await prefs.setBool(keyDayResetHourManualOverride, value);
    } catch (_) {}
  }

  Future<int> getDayResetHour() async {
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      return prefs.getInt(keyDayResetHour) ?? 5;
    } catch (_) {
      return 5;
    }
  }

  Future<void> saveDayResetHour(int hour) async {
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      await prefs.setInt(keyDayResetHour, hour);
    } catch (_) {}
  }

  bool getInitialShowRestTime() {
    try {
      return _prefs?.getBool(keyShowRestTime) ?? true;
    } catch (_) {
      return true;
    }
  }

  Future<bool> getShowRestTime() async {
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      return prefs.getBool(keyShowRestTime) ?? true;
    } catch (_) {
      return true;
    }
  }

  Future<void> saveShowRestTime(bool value) async {
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      await prefs.setBool(keyShowRestTime, value);
    } catch (_) {}
  }

  String getInitialAppFont() {
    try {
      return normalizeAppFont(_prefs?.getString(keyAppFont));
    } catch (_) {
      return '';
    }
  }

  Future<String> getAppFont() async {
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      return normalizeAppFont(prefs.getString(keyAppFont));
    } catch (_) {
      return '';
    }
  }

  Future<void> saveAppFont(String value) async {
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      await prefs.setString(keyAppFont, normalizeAppFont(value));
    } catch (_) {}
  }

  Future<String?> getThemePresetId() async {
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      return prefs.getString(keyThemePreset);
    } catch (_) {
      return null;
    }
  }

  String? getInitialThemePresetId() {
    try {
      return _prefs?.getString(keyThemePreset);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveThemePresetId(String themeId) async {
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      await prefs.setString(keyThemePreset, themeId);
    } catch (_) {}
  }

  Future<String> getDarkThemePresetId() async {
    final prefs = _prefs ?? await SharedPreferences.getInstance();
    return prefs.getString(keyDarkThemePreset) ?? 'amoled_lilac';
  }

  Future<String> getLightThemePresetId() async {
    final prefs = _prefs ?? await SharedPreferences.getInstance();
    return prefs.getString(keyLightThemePreset) ?? 'daylight_lilac';
  }

  Future<void> saveSystemThemePresetIds({
    required String darkId,
    required String lightId,
  }) async {
    final prefs = _prefs ?? await SharedPreferences.getInstance();
    await prefs.setString(keyDarkThemePreset, darkId);
    await prefs.setString(keyLightThemePreset, lightId);
  }

  String getInitialAlarmSound() {
    try {
      final raw = _prefs?.getString(keyAlarmSound)?.trim();
      return (raw == null || raw.isEmpty) ? 'default' : raw;
    } catch (_) {
      return 'default';
    }
  }

  Future<String> getAlarmSound() async {
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      final raw = prefs.getString(keyAlarmSound)?.trim();
      return (raw == null || raw.isEmpty) ? 'default' : raw;
    } catch (_) {
      return 'default';
    }
  }

  Future<void> saveAlarmSound(String value) async {
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      final normalized = value.trim().isEmpty ? 'default' : value.trim();
      await prefs.setString(keyAlarmSound, normalized);
    } catch (_) {}
  }

  int getInitialAlarmRepeatCount() {
    try {
      return (_prefs?.getInt(keyAlarmRepeatCount) ?? 3).clamp(1, 5).toInt();
    } catch (_) {
      return 3;
    }
  }

  Future<int> getAlarmRepeatCount() async {
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      return (prefs.getInt(keyAlarmRepeatCount) ?? 3).clamp(1, 5).toInt();
    } catch (_) {
      return 3;
    }
  }

  Future<void> saveAlarmRepeatCount(int value) async {
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      await prefs.setInt(keyAlarmRepeatCount, value.clamp(1, 5).toInt());
    } catch (_) {}
  }
}
