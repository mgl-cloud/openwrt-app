import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/wrt_components.dart';
import '../../../wireless/data/wireless_data_source.dart';
import '../widgets/router_status_widgets.dart';

class RouterWifiScreen extends StatelessWidget {
  const RouterWifiScreen({
    required this.radios,
    required this.busy,
    required this.onToggle,
    required this.onEditSsid,
    required this.onEditRadio,
    super.key,
  });

  final List<WirelessRadio> radios;
  final bool busy;
  final ValueChanged<WirelessRadio> onToggle;
  final ValueChanged<WirelessInterface> onEditSsid;
  final ValueChanged<WirelessRadio> onEditRadio;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    WirelessRadio? band(String value) {
      for (final radio in radios) {
        if (radio.band == value) return radio;
      }
      return null;
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Wi-Fi networks', style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 3),
            Text('Manage radios, networks and security', style: theme.textTheme.bodySmall),
          ])),
          IconButton(onPressed: null, tooltip: 'Wireless settings',
            icon: const Icon(Icons.tune)),
        ]),
        const SizedBox(height: 16),
        if (radios.isEmpty)
          const WrtCard(child: ListTile(
            leading: Icon(Icons.wifi_off), title: Text('No wireless radios found'),
            subtitle: Text('Refresh the router or check wireless RPC permissions.')))
        else ...[
          Row(children: [
            Expanded(child: _BandCard(title: '5 GHz',
              radio: band('5g') ?? radios.first, tint: const Color(0xFF20C997))),
            const SizedBox(width: 10),
            Expanded(child: _BandCard(title: '2.4 GHz',
              radio: band('2g') ?? (radios.length > 1 ? radios[1] : radios.first),
              tint: const Color(0xFFF4B740))),
          ]),
          const SizedBox(height: 14),
          for (final radio in radios)
            _RadioCard(radio: radio, busy: busy, onToggle: onToggle,
              onEditSsid: onEditSsid, onEditRadio: onEditRadio),
        ],
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(17),
          decoration: BoxDecoration(
            color: colors.surfaceContainer,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(children: [
            Icon(Icons.radar, color: colors.primary, size: 27),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Channel configuration', style: theme.textTheme.titleMedium),
              Text('Review channel and bandwidth settings.', style: theme.textTheme.bodySmall),
            ])),
            TextButton(
              onPressed: busy || radios.isEmpty ? null : () => onEditRadio(radios.first),
              child: const Text('Configure'),
            ),
          ]),
        ),
      ],
    );
  }
}

class _BandCard extends StatelessWidget {
  const _BandCard({required this.title, required this.radio, required this.tint});
  final String title;
  final WirelessRadio radio;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: theme.colorScheme.outlineVariant.withValues(alpha: .7)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: theme.textTheme.titleSmall?.copyWith(color: tint, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Text('Channel ${radio.channel.isEmpty ? '—' : radio.channel}',
          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        Text(radio.bandwidth.isEmpty ? 'Bandwidth unavailable' : radio.bandwidth,
          style: theme.textTheme.bodySmall),
        const SizedBox(height: 4),
        Text('${radio.interfaces.length} network(s)', style: theme.textTheme.labelSmall),
      ]),
    );
  }
}

class _RadioCard extends StatelessWidget {
  const _RadioCard({required this.radio, required this.busy, required this.onToggle,
    required this.onEditSsid, required this.onEditRadio});
  final WirelessRadio radio;
  final bool busy;
  final ValueChanged<WirelessRadio> onToggle;
  final ValueChanged<WirelessInterface> onEditSsid;
  final ValueChanged<WirelessRadio> onEditRadio;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.outlineVariant.withValues(alpha: .7)),
      ),
      child: Column(children: [
        Row(children: [
          Container(width: 42, height: 42,
            decoration: BoxDecoration(color: colors.primary.withValues(alpha: .13), shape: BoxShape.circle),
            child: Icon(Icons.wifi, color: colors.primary)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(radio.device, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            Text('${radio.band.isEmpty ? 'Band not reported' : radio.band.toUpperCase()} · ${radio.channel.isEmpty ? 'Auto channel' : 'Channel ${radio.channel}'}',
              style: theme.textTheme.bodySmall),
          ])),
          Switch.adaptive(value: radio.enabled, onChanged: busy ? null : (_) => onToggle(radio)),
        ]),
        if (radio.interfaces.isNotEmpty) ...[
          const SizedBox(height: 10),
          for (final network in radio.interfaces)
            Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(color: colors.surfaceContainerLow, borderRadius: BorderRadius.circular(15)),
              child: Row(children: [
                Icon(Icons.wifi_tethering, color: colors.primary, size: 20),
                const SizedBox(width: 10),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(network.ssid.isEmpty ? network.name : network.ssid,
                    style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 3),
                  Text('${network.encryption.isEmpty ? 'Security unavailable' : network.encryption.toUpperCase()} · ${network.mode}',
                    style: theme.textTheme.bodySmall),
                ])),
                IconButton(onPressed: busy ? null : () => onEditSsid(network),
                  tooltip: 'Edit network', icon: const Icon(Icons.edit_outlined)),
              ]),
            ),
        ] else
          Padding(padding: const EdgeInsets.only(top: 12),
            child: Text('No SSID is currently associated with this radio.', style: theme.textTheme.bodySmall)),
        Align(alignment: Alignment.centerRight,
          child: TextButton.icon(onPressed: busy ? null : () => onEditRadio(radio),
            icon: const Icon(Icons.settings_outlined, size: 17), label: const Text('Radio settings'))),
      ]),
    );
  }
}
