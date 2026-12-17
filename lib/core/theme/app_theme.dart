import 'package:material_ui/material_ui.dart';

import 'theme_controller.dart';
import 'design_tokens.dart';

abstract final class AppTheme {
  static ThemeData light(AppAccent accent) => _build(Brightness.light, accent);
  static ThemeData dark(AppAccent accent) => _build(Brightness.dark, accent);

  static Color _darkOnPrimary(AppAccent accent) => switch (accent) {
    AppAccent.jade => const Color(0xFF022C22),
    AppAccent.sapphire => const Color(0xFF0F172A),
    AppAccent.amber => const Color(0xFF451A03),
    AppAccent.violet => const Color(0xFF2E1065),
    AppAccent.coral => const Color(0xFF431407),
  };

  static ThemeData _build(Brightness brightness, AppAccent accent) {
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
      tertiary: Color(isDark ? DesignTokens.amberDark : DesignTokens.amberLight),
      surface: Color(isDark ? DesignTokens.surfaceDark : DesignTokens.surfaceLight),
      surfaceDim: Color(isDark ? DesignTokens.surfaceDarkDim : DesignTokens.surfaceLightDim),
      surfaceBright: Color(isDark ? DesignTokens.surfaceDarkBright : DesignTokens.surfaceLightBright),
      surfaceContainerLowest: Color(isDark ? DesignTokens.surfaceDarkLowest : DesignTokens.surfaceLightLowest),
      surfaceContainerLow:
          Color(isDark ? DesignTokens.surfaceDarkLow : DesignTokens.surfaceLightLow),
      surfaceContainer:
          Color(isDark ? DesignTokens.surfaceDarkContainer : DesignTokens.surfaceLightContainer),
      surfaceContainerHigh:
          Color(isDark ? DesignTokens.surfaceDarkHigh : DesignTokens.surfaceLightHigh),
      surfaceContainerHighest:
          Color(isDark ? DesignTokens.surfaceDarkHighest : DesignTokens.surfaceLightHighest),
      onSurface: Color(isDark ? DesignTokens.textDark : DesignTokens.textLight),
      onSurfaceVariant:
          Color(isDark ? DesignTokens.mutedDark : DesignTokens.mutedLight),
      outline: const Color(0xFF64748B),
      outlineVariant:
          Color(isDark ? DesignTokens.borderDark : DesignTokens.borderLight),
    );
    final textTheme = Typography.material2021().black.apply(
      bodyColor: scheme.onSurface,
      displayColor: scheme.onSurface,
      fontFamily: DesignTokens.fontFamily,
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
          borderRadius: BorderRadius.circular(DesignTokens.radiusCard),
          side: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.65),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerLow,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(DesignTokens.radiusControl),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(DesignTokens.radiusControl),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(DesignTokens.radiusControl),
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
          borderRadius: BorderRadius.circular(DesignTokens.radiusControl),
        ),
      ),
    );
  }
}