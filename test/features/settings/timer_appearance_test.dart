import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:desky/core/theme/app_text_styles.dart';
import 'package:desky/core/theme/timer_appearance.dart';
import 'package:desky/data/repositories/settings_repository.dart';
import 'package:desky/features/settings/settings_notifier.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('repository persists and normalizes timer appearance', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final repo = SettingsRepository(prefs: prefs);

    expect(await repo.getTimerBackground(), timerBackgroundTheme);
    expect(await repo.getTimerFont(), timerFontDigital);

    await repo.saveTimerBackground(timerBackgroundAurora);
    await repo.saveTimerFont(timerFontPretendard);

    expect(await repo.getTimerBackground(), timerBackgroundAurora);
    expect(await repo.getTimerFont(), timerFontPretendard);

    await repo.saveTimerBackground('invalid');
    await repo.saveTimerFont('invalid');

    expect(await repo.getTimerBackground(), timerBackgroundTheme);
    expect(await repo.getTimerFont(), timerFontDigital);
  });

  test('notifier hydrates and updates appearance preferences', () async {
    SharedPreferences.setMockInitialValues({
      SettingsRepository.keyTimerBackground: timerBackgroundSunset,
      SettingsRepository.keyTimerFont: timerFontSfPro,
    });
    final prefs = await SharedPreferences.getInstance();
    final notifier = SettingsNotifier(SettingsRepository(prefs: prefs));
    addTearDown(notifier.dispose);
    await notifier.init();

    expect(notifier.state.timerBackground, timerBackgroundSunset);
    expect(notifier.state.timerFont, timerFontSfPro);

    await notifier.setTimerBackground(timerBackgroundAurora);
    await notifier.setTimerFont(timerFontPretendard);

    expect(notifier.state.timerBackground, timerBackgroundAurora);
    expect(notifier.state.timerFont, timerFontPretendard);
    expect(prefs.getString(SettingsRepository.keyTimerBackground),
        timerBackgroundAurora);
    expect(prefs.getString(SettingsRepository.keyTimerFont),
        timerFontPretendard);
  });

  test('font selection uses bundled families and safe default', () {
    expect(timerFontFamilyName(timerFontDigital), AppTextStyles.fontTimer);
    expect(timerFontFamilyName(timerFontSfPro), AppTextStyles.fontDisplay);
    expect(timerFontFamilyName(timerFontPretendard), 'Pretendard');
    expect(timerFontFamilyName('invalid'), AppTextStyles.fontTimer);
  });
}
