import 'package:material_ui/material_ui.dart';

import 'theme_controller.dart';

abstract final class AppTheme {
  static ThemeData light(AppAccent accent) => _build(Brightness.light, accent);
  static ThemeData dark(AppAccent accent) => _build(Brightness.dark, accent);

  static Color _darkOnPrimary(AppAccent accent) => switch (accent) {\n    AppAccent.jade => const Color(0xFF022C22),\n    AppAccent.sapphire => const Color(0xFF0F172A),\n    AppAccent.amber => const Color(0xFF451A03),\n    AppAccent.violet => const Color(0xFF2E1065),\n    AppAccent.coral => const Color(0xFF431407),\n  };\n\n  static ThemeData _build(Brightness brightness, AppAccent accent) {
    final isDark = brightness == Brightness.dark;
    final seed = isDark ? Color(accent.darkSeedValue) : Color(accent.lightSeedValue);
    final generated = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: brightness,
    );
    final scheme = generated.copyWith(
      primary: seed,
      onPrimary: isDark ? _darkOnPrimary(accent) : Colors.white,
      secondary: seed,
      tertiary: isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309),
      surface: isDark ? const Color(0xFF0F1115) : const Color(0xFFF5F7FA),
      surfaceDim: isDark ? const Color(0xFF090B0E) : const Color(0xFFE2E8F0),
      surfaceBright: isDark ? const Color(0xFF1E222B) : Colors.white,
      surfaceContainerLowest: isDark ? const Color(0xFF171A21) : Colors.white,
      surfaceContainerLow:
          isDark ? const Color(0xFF1E222B) : const Color(0xFFF1F5F9),
      surfaceContainer:
          isDark ? const Color(0xFF242934) : const Color(0xFFE2E8F0),
      surfaceContainerHigh:
          isDark ? const Color(0xFF2A303C) : const Color(0xFFCBD5E1),
      surfaceContainerHighest:
          isDark ? const Color(0xFF333A48) : const Color(0xFF94A3B8),
      onSurface: isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A),
      onSurfaceVariant:
          isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569),
      outline: const Color(0xFF64748B),
      outlineVariant:
          isDark ? const Color(0xFF2A303C) : const Color(0xFFE2E8F0),
    );
    final textTheme = Typography.material2021().black.apply(
      bodyColor: scheme.onSurface,
      displayColor: scheme.onSurface,
      fontFamily: 'Plus Jakarta Sans',
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      textTheme: textTheme.copyWith(
        headlineMedium: textTheme.headlineMedium?.copyWith(
          fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: -0.25,
        ),
        titleLarge: textTheme.titleLarge?.copyWith(
          fontSize: 18, fontWeight: FontWeight.w700,
        ),
        titleMedium: textTheme.titleMedium?.copyWith(
          fontSize: 15, fontWeight: FontWeight.w600,
        ),
        bodyMedium: textTheme.bodyMedium?.copyWith(fontSize: 14),
        bodySmall: textTheme.bodySmall?.copyWith(
          fontSize: 12, color: scheme.onSurfaceVariant,
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge?.copyWith(
          color: scheme.onSurface, fontWeight: FontWeight.w700,
        ),
      ),
      cardTheme: CardThemeData(
        color: scheme.surfaceContainerLowest,
        elevation: 0,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.65),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerLow,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.primary, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(44, 44),
          shape: const StadiumBorder(),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: const StadiumBorder(),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant.withValues(alpha: 0.55),
        thickness: 1,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surfaceContainerLowest,
        indicatorColor: scheme.primary.withValues(alpha: 0.14),
        elevation: 0,
        labelTextStyle: WidgetStatePropertyAll(
          TextStyle(
            fontSize: 11, fontWeight: FontWeight.w600,
            color: scheme.onSurfaceVariant,
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
    );
  }
}