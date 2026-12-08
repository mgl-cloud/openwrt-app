import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/wrt_components.dart';
import '../../data/router_overview_data_source.dart';
import '../widgets/router_status_widgets.dart';

class RouterSystemScreen extends StatelessWidget {
  const RouterSystemScreen({
    required this.overview,
    required this.connectedName,
    required this.onOpenThemeSettings,
    required this.onSwitchRouter,
    super.key,
  });

  final RouterOverview overview;
  final String connectedName;
  final VoidCallback onOpenThemeSettings;
  final VoidCallback onSwitchRouter;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        Text(
          'System & settings',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 5),
        Text(
          'Router information and app preferences',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 18),
        WrtCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              _infoTile(context, 'Model', overview.model, Icons.router_outlined),
              const Divider(height: 1, indent: 56),
              _infoTile(
                context,
                'Board',
                overview.boardName,
                Icons.developer_board_outlined,
              ),
              const Divider(height: 1, indent: 56),
              _infoTile(
                context,
                'Firmware',
                overview.firmware,
                Icons.system_update_alt,
              ),
              const Divider(height: 1, indent: 56),
              _infoTile(context, 'Kernel', overview.kernel, Icons.terminal),
              const Divider(height: 1, indent: 56),
              _infoTile(
                context,
                'Hostname',
                overview.hostname,
                Icons.computer_outlined,
              ),
              const Divider(height: 1, indent: 56),
              _infoTile(
                context,
                'Uptime',
                formatRouterUptime(overview.uptime),
                Icons.schedule,
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const WrtSectionHeader(title: 'App preferences'),
        WrtCard(
          padding: EdgeInsets.zero,
          child: ListTile(
            leading: const Icon(Icons.palette_outlined),
            title: const Text('Theme & appearance'),
            subtitle: const Text('Dark mode, light mode and accent colors'),
            trailing: const Icon(Icons.chevron_right),
            onTap: onOpenThemeSettings,
          ),
        ),
        const SizedBox(height: 20),
        const WrtSectionHeader(title: 'Session'),
        WrtCard(
          padding: EdgeInsets.zero,
          child: ListTile(
            leading: const Icon(Icons.swap_horiz),
            title: const Text('Switch router'),
            subtitle: Text(connectedName),
            trailing: const Icon(Icons.chevron_right),
            onTap: onSwitchRouter,
          ),
        ),
      ],
    );
  }

  Widget _infoTile(
    BuildContext context,
    String title,
    String value,
    IconData icon,
  ) {
    return ListTile(
      leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
      title: Text(title),
      subtitle: WrtMonoText(value.isEmpty ? '—' : value),
    );
  }
}
