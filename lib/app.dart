import 'package:material_ui/material_ui.dart';

import 'core/theme/app_theme.dart';
import 'features/routers/presentation/router_connection_screen.dart';

class OpenWrtApp extends StatelessWidget {
  const OpenWrtApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'OpenWrt Manager',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.system,
      home: const RouterConnectionScreen(),
    );
  }
}
