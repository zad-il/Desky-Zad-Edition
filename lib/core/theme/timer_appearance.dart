import 'app_text_styles.dart';

const timerBackgroundTheme = 'theme';
const timerBackgroundAurora = 'aurora';
const timerBackgroundSunset = 'sunset';

const timerFontDigital = 'digital';
const timerFontSfPro = 'sf_pro';
const timerFontPretendard = 'pretendard';

const _backgrounds = {
  timerBackgroundTheme,
  timerBackgroundAurora,
  timerBackgroundSunset,
};
const _fonts = {timerFontDigital, timerFontSfPro, timerFontPretendard};

String normalizeTimerBackground(String? value) =>
    _backgrounds.contains(value) ? value! : timerBackgroundTheme;

String normalizeTimerFont(String? value) =>
    _fonts.contains(value) ? value! : timerFontDigital;

String timerFontFamilyName(String? value) {
  switch (normalizeTimerFont(value)) {
    case timerFontSfPro:
      return AppTextStyles.fontDisplay;
    case timerFontPretendard:
      return 'Pretendard';
    default:
      return AppTextStyles.fontTimer;
  }
}
