import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/wrt_components.dart';
import '../../data/router_overview_data_source.dart';
import '../../../wireless/data/wireless_data_source.dart';
import '../widgets/router_status_widgets.dart';

class RouterDashboardScreen extends StatelessWidget {
  const RouterDashboardScreen({
    required this.overview,
    required this.connectedName,
    required this.wirelessRadios,
    required this.busy,
    required this.onRefresh,
    required this.onManageWifi,
    required this.onToggleRadio,
    required this.onToggleInterface,
    required this.onRenewDhcp,
    super.key,
  });

  final RouterOverview overview;
  final String connectedName;
  final List<WirelessRadio> wirelessRadios;
  final bool busy;
  final VoidCallback onRefresh;
  final VoidCallback onManageWifi;
  final ValueChanged<WirelessRadio> onToggleRadio;
  final ValueChanged<RouterInterface> onToggleInterface;
  final ValueChanged<RouterInterface> onRenewDhcp;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final activeInterfaces =
        overview.interfaces.where((item) => item.isUp).length;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Router overview',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    overview.hostname.isEmpty
                        ? 'Your OpenWrt network at a glance'
                        : overview.hostname,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const WrtStatusPill(label: 'Connected'),
          ],
        ),
        const SizedBox(height: 18),
        WrtCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.router, color: colors.primary),
                  const SizedBox(width: 8),
                  const Text(
                    'Router',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const Spacer(),
                  WrtStatusPill(
                    label: 'Online',
                    icon: Icons.circle,
                    color: colors.primary,
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                overview.model.isEmpty ? connectedName : overview.model,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 5),
              WrtMonoText(
                overview.firmware.isEmpty ? 'OpenWrt' : overview.firmware,
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Icon(
                    Icons.schedule,
                    size: 16,
                    color: colors.onSurfaceVariant,
                  ),
                  const SizedBox(width: 7),
                  Text(
                    'Uptime  ${formatRouterUptime(overview.uptime)}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        const WrtSectionHeader(
          title: 'Network at a glance',
          subtitle: 'Live information reported by your router',
        ),
        GridView.count(
          crossAxisCount: 2,
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: 1.45,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            WrtMetricCard(
              label: 'Connected devices',
              value: '${overview.clients.length}',
              icon: Icons.devices_outlined,
              detail: 'DHCP leases',
            ),
            WrtMetricCard(
              label: 'Active interfaces',
              value: '$activeInterfaces',
              icon: Icons.account_tree_outlined,
              detail: 'of ${overview.interfaces.length} interfaces',
            ),
            WrtMetricCard(
              label: 'Wi-Fi radios',
              value: '${wirelessRadios.length}',
              icon: Icons.wifi,
              detail: 'Detected radios',
            ),
            WrtMetricCard(
              label: 'Firmware',
              value: overview.firmware.isEmpty ? '—' : 'Ready',
              icon: Icons.system_update_alt,
              detail: overview.kernel.isEmpty ? 'OpenWrt' : overview.kernel,
            ),
          ],
        ),
        const SizedBox(height: 22),
        WrtSectionHeader(
          title: 'Wi-Fi radios',
          subtitle: 'Control wireless radios',
          trailing: TextButton(
            onPressed: onManageWifi,
            child: const Text('Manage'),
          ),
        ),
        if (wirelessRadios.isEmpty)
          const WrtCard(
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.wifi_off),
              title: Text('Wireless status unavailable'),
              subtitle: Text(
                'The router account may not have access to network.wireless.',
              ),
            ),
          )
        else
          for (final radio in wirelessRadios)
            WirelessRadioCard(
              radio: radio,
              busy: busy,
              compact: true,
              onToggle: (_) => onToggleRadio(radio),
            ),
        const SizedBox(height: 22),
        WrtSectionHeader(
          title: 'Network interfaces',
          trailing: TextButton(
            onPressed: onRefresh,
            child: const Text('Refresh'),
          ),
        ),
        NetworkInterfaceCard(
          interfaces: overview.interfaces,
          busy: busy,
          onRenewDhcp: onRenewDhcp,
          onToggleInterface: onToggleInterface,
        ),
      ],
    );
  }
}
