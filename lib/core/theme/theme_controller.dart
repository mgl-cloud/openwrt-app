import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

enum AppAppearanceMode { system, light, dark }

enum AppAccent {
  jade(Color(0xFF047857), Color(0xFF34D399), 'Emerald Jade'),
  sapphire(Color(0xFF1D4ED8), Color(0xFF60A5FA), 'Sapphire Blue'),
  amber(Color(0xFFB45309), Color(0xFFFBBF24), 'Amber Gold'),
  violet(Color(0xFF6D28D9), Color(0xFFA78BFA), 'Neon Violet'),
  coral(Color(0xFFC2410C), Color(0xFFFB923C), 'Coral Red');

  const AppAccent(this.lightSeed, this.darkSeed, this.label);

  final Color lightSeed;
  final Color darkSeed;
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

/// Owns user appearance preferences; widgets never persist theme values.
class ThemeController extends ChangeNotifier {
  ThemeController({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage() {
    _restore();
  }

  static const _storageKey = 'openwrt.appearance.v1';
  final FlutterSecureStorage _storage;
  ThemePreferences _preferences = const ThemePreferences();

  ThemePreferences get preferences => _preferences;

  ThemeMode get themeMode => switch (_preferences.mode) {
        AppAppearanceMode.system => ThemeMode.system,
        AppAppearanceMode.light => ThemeMode.light,
        AppAppearanceMode.dark => ThemeMode.dark,
      };

  Future<void> setMode(AppAppearanceMode mode) =>
      _update(_preferences.copyWith(mode: mode));

  Future<void> setAccent(AppAccent accent) =>
      _update(_preferences.copyWith(accent: accent));

  Future<void> _update(ThemePreferences value) async {
    _preferences = value;
    notifyListeners();
    await _storage.write(
      key: _storageKey,
      value: jsonEncode(value.toJson()),
    );
  }

  Future<void> _restore() async {
    try {
      final raw = await _storage.read(key: _storageKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      _preferences = ThemePreferences.fromJson(
        Map<String, dynamic>.from(decoded),
      );
      notifyListeners();
    } catch (_) {
      // Invalid or unavailable preferences fall back to design defaults.
    }
  }
}

final themeControllerProvider = ChangeNotifierProvider<ThemeController>(
  (ref) => ThemeController(),
);
