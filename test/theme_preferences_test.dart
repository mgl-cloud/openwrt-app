import 'package:flutter_test/flutter_test.dart';
import 'package:openwrt_app/core/theme/theme_controller.dart';

void main() {
  group('ThemePreferences', () {
    test('uses Obsidian Signal defaults', () {
      const preferences = ThemePreferences();
      expect(preferences.mode, AppAppearanceMode.dark);
      expect(preferences.accent, AppAccent.jade);
    });

    test('round trips appearance mode and accent', () {
      final preferences = ThemePreferences.fromJson({
        'mode': 'light',
        'accent': 'violet',
      });
      expect(preferences.mode, AppAppearanceMode.light);
      expect(preferences.accent, AppAccent.violet);
      expect(preferences.toJson(), {
        'mode': 'light',
        'accent': 'violet',
      });
    });

    test('falls back safely for unknown preference values', () {
      final preferences = ThemePreferences.fromJson({
        'mode': 'future-mode',
        'accent': 'unknown',
      });
      expect(preferences.mode, AppAppearanceMode.dark);
      expect(preferences.accent, AppAccent.jade);
    });
  });
}