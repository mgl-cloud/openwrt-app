import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/theme/app_theme.dart';
import 'core/theme/theme_controller.dart';
import 'features/routers/presentation/router_connection_screen.dart';

class OpenWrtApp extends ConsumerWidget {
  const OpenWrtApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preferences = ref.watch(themeControllerProvider);
    final mode = switch (preferences.mode) {
      AppAppearanceMode.system => ThemeMode.system,
      AppAppearanceMode.light => ThemeMode.light,
      AppAppearanceMode.dark => ThemeMode.dark,
    };
    return MaterialApp(
      title: 'WrtPulse',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(preferences.accent),
      darkTheme: AppTheme.dark(preferences.accent),
      themeMode: mode,
      home: const RouterConnectionScreen(),
    );
  }
}