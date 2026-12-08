import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

enum AppAppearanceMode { system, light, dark }

enum AppAccent {
  jade(0xFF047857, 0xFF34D399, 'Emerald Jade'),
  sapphire(0xFF1D4ED8, 0xFF60A5FA, 'Sapphire Blue'),
  amber(0xFFB45309, 0xFFFBBF24, 'Amber Gold'),
  violet(0xFF6D28D9, 0xFFA78BFA, 'Neon Violet'),
  coral(0xFFC2410C, 0xFFFB923C, 'Coral Red');

  const AppAccent(this.lightSeedValue, this.darkSeedValue, this.label);

  final int lightSeedValue;
  final int darkSeedValue;
  final String label;
}

class ThemePreferences {
  const ThemePreferences({
    this.mode = AppAppearanceMode.dark,
    this.accent = AppAccent.jade,
  });

  final AppAppearanceMode mode;
  final AppAccent accent;

  ThemePreferences copyWith({
    AppAppearanceMode? mode,
    AppAccent? accent,
  }) {
    return ThemePreferences(
      mode: mode ?? this.mode,
      accent: accent ?? this.accent,
    );
  }

  Map<String, Object> toJson() => {
        'mode': mode.name,
        'accent': accent.name,
      };

  factory ThemePreferences.fromJson(Map<String, dynamic> json) {
    return ThemePreferences(
      mode: AppAppearanceMode.values.firstWhere(
        (value) => value.name == json['mode'],
        orElse: () => AppAppearanceMode.dark,
      ),
      accent: AppAccent.values.firstWhere(
        (value) => value.name == json['accent'],
        orElse: () => AppAccent.jade,
      ),
    );
  }
}

/// Owns persisted appearance preferences, independent from presentation.
class ThemeController extends Notifier<ThemePreferences> {
  static const _storageKey = 'openwrt.appearance.v1';
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  @override
  ThemePreferences build() {
    _restore();
    return const ThemePreferences();
  }

  Future<void> setMode(AppAppearanceMode mode) =>
      _update(state.copyWith(mode: mode));

  Future<void> setAccent(AppAccent accent) =>
      _update(state.copyWith(accent: accent));

  Future<void> _update(ThemePreferences value) async {
    state = value;
    try {
      await _storage.write(
        key: _storageKey,
        value: jsonEncode(value.toJson()),
      );
    } catch (_) {
      // Keep the in-memory preference even if persistence is unavailable.
    }
  }

  Future<void> _restore() async {
    try {
      final raw = await _storage.read(key: _storageKey);
      if (raw == null || raw.isEmpty || !ref.mounted) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      state = ThemePreferences.fromJson(Map<String, dynamic>.from(decoded));
    } catch (_) {
      // Invalid or unavailable preferences fall back to design defaults.
    }
  }
}

final themeControllerProvider =
    NotifierProvider<ThemeController, ThemePreferences>(ThemeController.new);
