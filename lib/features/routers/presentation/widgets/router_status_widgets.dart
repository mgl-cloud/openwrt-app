import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/wrt_components.dart';
import '../../../wireless/data/wireless_data_source.dart';
import '../../data/router_overview_data_source.dart';

String formatRouterUptime(int? seconds) {
  if (seconds == null || seconds < 0) return '—';
  final days = seconds ~/ 86400;
  final hours = (seconds % 86400) ~/ 3600;
  final minutes = (seconds % 3600) ~/ 60;
  if (days > 0) return '${days}d ${hours}h';
  if (hours > 0) return '${hours}h ${minutes}m';
  return '${minutes}m';
}

class WirelessRadioCard extends StatelessWidget {
  const WirelessRadioCard({
    required this.radio,
    required this.busy,
    required this.onToggle,
    this.compact = false,
    this.onEditInterface,
    this.onEditRadio,
    super.key,
  });

  final WirelessRadio radio;
  final bool busy;
  final ValueChanged<bool> onToggle;
  final bool compact;
  final ValueChanged<WirelessInterface>? onEditInterface;
  final ValueChanged<WirelessRadio>? onEditRadio;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: WrtCard(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
        child: Column(
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(Icons.wifi, color: colors.primary),
              ),
              title: Text(
                radio.device,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text([
                if (radio.channel.isNotEmpty) 'Channel ${radio.channel}',
                if (radio.band.isNotEmpty) '${radio.band.toUpperCase()} band',
                if (radio.bandwidth.isNotEmpty) radio.bandwidth,
                radio.up ? 'Radio active' : 'Radio inactive',
              ].join(' · ')),
              value: radio.enabled,
              onChanged: busy ? null : onToggle,
            ),
            if (onEditRadio != null)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: busy ? null : () => onEditRadio!(radio),
                  icon: const Icon(Icons.tune, size: 17),
                  label: const Text('Radio settings'),
                ),
              ),
            if (radio.interfaces.isNotEmpty) ...[
              const Divider(height: 14),
              for (final iface in radio.interfaces)
                Padding(
                  padding: const EdgeInsets.only(top: 7),
                  child: Row(
                    children: [
                      Icon(
                        iface.up ? Icons.wifi : Icons.wifi_off,
                        size: 18,
                        color: iface.up
                            ? colors.primary
                            : colors.onSurfaceVariant,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              iface.ssid.isEmpty ? iface.name : iface.ssid,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (!compact || iface.mode.isNotEmpty)
                              Text(
                                [
                                  if (iface.mode.isNotEmpty) iface.mode,
                                  if (iface.encryption.isNotEmpty)
                                    iface.encryption,
                                  if (iface.network.isNotEmpty)
                                    iface.network,
                                ].join(' · '),
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                          ],
                        ),
                      ),
                      if (onEditInterface != null && iface.section.isNotEmpty)
                        IconButton(
                          tooltip: 'Edit Wi-Fi security settings',
                          visualDensity: VisualDensity.compact,
                          onPressed: busy ? null : () => onEditInterface!(iface),
                          icon: const Icon(Icons.edit_outlined, size: 18),
                        ),
                      WrtStatusPill(
                        label: iface.up ? 'Up' : 'Down',
                        icon: iface.up ? Icons.check_circle : Icons.cancel,
                        color: iface.up ? colors.primary : colors.error,
                      ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class NetworkInterfaceCard extends StatelessWidget {
  const NetworkInterfaceCard({required this.interfaces, required this.busy, required this.onRenewDhcp, required this.onToggleInterface, super.key});

  final List<RouterInterface> interfaces;
  final bool busy;
  final ValueChanged<RouterInterface> onRenewDhcp;
  final ValueChanged<RouterInterface> onToggleInterface;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    if (interfaces.isEmpty) {
      return const WrtCard(
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('No interface data available'),
          subtitle: Text('Check router RPC permissions.'),
        ),
      );
    }
    return WrtCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var index = 0; index < interfaces.length; index++) ...[
            if (index > 0) const Divider(height: 1, indent: 58),
            ListTile(
              leading: Icon(
                interfaces[index].isUp
                    ? Icons.check_circle
                    : Icons.cancel_outlined,
                color: interfaces[index].isUp
                    ? colors.primary
                    : colors.error,
              ),
              title: Text(
                interfaces[index].name.isEmpty
                    ? 'Interface'
                    : interfaces[index].name,
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  WrtMonoText([interfaces[index].device, interfaces[index].ipv4Address].where((value) => value.isNotEmpty).join(' · ')),
                  if (interfaces[index].ipv6Addresses.isNotEmpty)
                    WrtMonoText(interfaces[index].ipv6Addresses.join(' · '), fontSize: 10),
                  if (interfaces[index].protocol.isNotEmpty)
                    Text('Protocol: ${interfaces[index].protocol}', style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
              trailing: Wrap(
                spacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (interfaces[index].supportsDhcpRenew)
                    TextButton.icon(
                      onPressed: busy ? null : () => onRenewDhcp(interfaces[index]),
                      icon: const Icon(Icons.refresh, size: 16),
                      label: const Text('Renew'),
                    ),
                  TextButton(
                    onPressed: busy ? null : () => onToggleInterface(interfaces[index]),
                    child: Text(interfaces[index].isUp ? 'Disable' : 'Enable'),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
