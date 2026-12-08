import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/theme/app_theme.dart';
import 'core/theme/theme_controller.dart';
import 'features/routers/presentation/router_connection_screen.dart';

class OpenWrtApp extends ConsumerWidget {
  const OpenWrtApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeControllerProvider);
    final accent = theme.preferences.accent;
    return MaterialApp(
      title: 'WrtPulse',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(accent),
      darkTheme: AppTheme.dark(accent),
      themeMode: theme.themeMode,
      home: const RouterConnectionScreen(),
    );
  }
}