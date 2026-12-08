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
    required this.onReboot,
    required this.onDisconnect,
    super.key,
  });

  final RouterOverview overview;
  final String connectedName;
  final VoidCallback onOpenThemeSettings;
  final VoidCallback onSwitchRouter;
  final VoidCallback onReboot;
  final VoidCallback onDisconnect;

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
        const WrtSectionHeader(
          title: 'Resource usage',
          subtitle: 'Live memory, swap and system load reported by OpenWrt',
        ),
        _ResourceUsageCard(overview: overview),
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
        const WrtSectionHeader(title: 'Router power'),
        WrtCard(
          padding: EdgeInsets.zero,
          child: ListTile(
            leading: const Icon(Icons.restart_alt),
            title: const Text('Reboot router'),
            subtitle: const Text('Restart OpenWrt and temporarily disconnect clients'),
            trailing: const Icon(Icons.chevron_right),
            onTap: onReboot,
          ),
        ),
        const SizedBox(height: 20),
        const WrtSectionHeader(title: 'Session'),
        WrtCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.swap_horiz),
            title: const Text('Switch router'),
            subtitle: Text(connectedName),
            trailing: const Icon(Icons.chevron_right),
                onTap: onSwitchRouter,
              ),
              const Divider(height: 1, indent: 56),
              ListTile(
                leading: const Icon(Icons.link_off),
                title: const Text('Disconnect'),
                subtitle: const Text('End the current router session'),
                trailing: const Icon(Icons.chevron_right),
                onTap: onDisconnect,
              ),
            ],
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


class _ResourceUsageCard extends StatelessWidget {
  const _ResourceUsageCard({required this.overview});

  final RouterOverview overview;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final memoryKnown = overview.memoryTotal > 0;
    final swapKnown = overview.swapTotal > 0;
    final memoryRatio = memoryKnown
        ? overview.memoryUsed / overview.memoryTotal
        : 0.0;
    final swapRatio = swapKnown ? overview.swapUsed / overview.swapTotal : 0.0;
    return WrtCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.memory_outlined),
              const SizedBox(width: 9),
              const Expanded(
                child: Text('Memory', style: TextStyle(fontWeight: FontWeight.w700)),
              ),
              Text(
                memoryKnown
                    ? '${_formatBytes(overview.memoryUsed)} / ${_formatBytes(overview.memoryTotal)}'
                    : 'Unavailable',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
          const SizedBox(height: 9),
          LinearProgressIndicator(
            value: memoryKnown ? memoryRatio.clamp(0.0, 1.0) : null,
            minHeight: 7,
            borderRadius: BorderRadius.circular(8),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Icon(Icons.swap_vert),
              const SizedBox(width: 9),
              const Expanded(
                child: Text('Swap', style: TextStyle(fontWeight: FontWeight.w700)),
              ),
              Text(
                swapKnown
                    ? '${_formatBytes(overview.swapUsed)} / ${_formatBytes(overview.swapTotal)}'
                    : 'Not configured',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
          const SizedBox(height: 9),
          LinearProgressIndicator(
            value: swapKnown ? swapRatio.clamp(0.0, 1.0) : 0,
            minHeight: 7,
            color: colors.tertiary,
            borderRadius: BorderRadius.circular(8),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              const Icon(Icons.speed_outlined),
              const SizedBox(width: 9),
              const Text('Load average', style: TextStyle(fontWeight: FontWeight.w700)),
              const Spacer(),
              Text(
                overview.loadAverage.isEmpty
                    ? 'Unavailable'
                    : overview.loadAverage
                        .map((value) => value.toStringAsFixed(2))
                        .join('  ·  '),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          if (overview.loadAverage.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 32, top: 4),
              child: Text(
                '1 min  ·  5 min  ·  15 min',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}
