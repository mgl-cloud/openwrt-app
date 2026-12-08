import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/wrt_components.dart';
import '../../data/router_overview_data_source.dart';

class RouterDevicesScreen extends StatelessWidget {
  const RouterDevicesScreen({required this.overview, super.key});

  final RouterOverview overview;

  @override
  Widget build(BuildContext context) {
    final clients = overview.clients;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        Text(
          'Connected devices',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 5),
        Text(
          '${clients.length} DHCP leases reported by your router',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 18),
        if (clients.isEmpty)
          const WrtCard(
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.devices_other),
              title: Text('No DHCP lease data'),
              subtitle: Text(
                'No active leases were returned, or DHCP RPC access is unavailable.',
              ),
            ),
          )
        else
          WrtCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var index = 0; index < clients.length; index++) ...[
                  if (index > 0) const Divider(height: 1, indent: 64),
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 6,
                    ),
                    leading: CircleAvatar(
                      backgroundColor: Theme.of(context)
                          .colorScheme.surfaceContainerHigh,
                      child: const Icon(Icons.devices_outlined),
                    ),
                    title: Text(
                      clients[index].hostname.isEmpty
                          ? 'Unknown device'
                          : clients[index].hostname,
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 4),
                        WrtMonoText(clients[index].ipAddress),
                        const SizedBox(height: 2),
                        WrtMonoText(
                          clients[index].macAddress,
                          fontSize: 11,
                        ),
                      ],
                    ),
                    trailing: const Icon(Icons.chevron_right),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}
