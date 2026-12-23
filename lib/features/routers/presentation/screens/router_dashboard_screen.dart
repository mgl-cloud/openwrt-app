// ignore_for_file: prefer_const_constructors, curly_braces_in_flow_control_structures

// ignore_for_file: prefer_const_constructors

import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/wrt_components.dart';
import '../../data/router_overview_data_source.dart';
import '../../data/router_management_data_source.dart';
import '../../../wireless/data/wireless_data_source.dart';
import '../widgets/router_status_widgets.dart';

class RouterDashboardScreen extends StatelessWidget {
  const RouterDashboardScreen({
    required this.overview,
    required this.connectedName,
    required this.wirelessRadios,
    required this.traffic,
    required this.trafficRates,
    required this.trafficHistory,
    required this.busy,
    required this.onRefresh,
    required this.onManageWifi,
    required this.onManageDevices,
    required this.onToggleRadio,
    required this.onToggleInterface,
    required this.onRenewDhcp,
    super.key,
  });

  final RouterOverview overview;
  final String connectedName;
  final List<WirelessRadio> wirelessRadios;
  final List<InterfaceTraffic> traffic;
  final Map<String, TrafficHistoryPoint> trafficRates;
  final Map<String, List<TrafficHistoryPoint>> trafficHistory;
  final bool busy;
  final VoidCallback onRefresh;
  final VoidCallback onManageWifi;
  final VoidCallback onManageDevices;
  final ValueChanged<WirelessRadio> onToggleRadio;
  final ValueChanged<RouterInterface> onToggleInterface;
  final ValueChanged<RouterInterface> onRenewDhcp;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    RouterInterface? findInterface(String name) {
      for (final item in overview.interfaces) {
        if (item.name.toLowerCase() == name) return item;
      }
      return null;
    }
    final wan = overview.interfaces.where((item) =>
      item.name.toLowerCase() == 'wan' || item.name.toLowerCase().contains('wan'))
      .fold<RouterInterface?>(null, (found, item) => found ?? item);
    final active = overview.interfaces.where((item) => item.isUp).length;
    final mainTraffic = trafficRates.entries
      .where((entry) => entry.key != 'lo')
      .fold<TrafficHistoryPoint?>(null, (best, entry) {
        if (best == null) return entry.value;
        final current = entry.value.rxBytesPerSecond + entry.value.txBytesPerSecond;
        final previous = best.rxBytesPerSecond + best.txBytesPerSecond;
        return current > previous ? entry.value : best;
      });
    final rx = mainTraffic?.rxBytesPerSecond ?? 0;
    final tx = mainTraffic?.txBytesPerSecond ?? 0;
    final memoryPercent = overview.memoryTotal > 0
      ? (overview.memoryUsed / overview.memoryTotal * 100).round() : null;
    final load = overview.loadAverage.isEmpty ? null : overview.loadAverage.first;

    return RefreshIndicator(
      onRefresh: () async => onRefresh(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
        children: [
          Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(overview.hostname.isEmpty ? connectedName : overview.hostname,
                style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(overview.firmware.isEmpty ? 'OpenWrt' : overview.firmware,
                style: theme.textTheme.bodySmall),
            ])),
            IconButton(onPressed: busy ? null : onRefresh,
              tooltip: 'Refresh router status', icon: const Icon(Icons.refresh)),
          ]),
          const SizedBox(height: 14),
          _Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              _StatusDot(color: wan?.isUp == false ? colors.error : const Color(0xFF059669)),
              const SizedBox(width: 8),
              Text(wan?.isUp == false ? 'WAN Offline' : 'WAN status',
                style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w800)),
              const Spacer(),
              Text(wan?.isUp == false ? 'Disconnected' : 'Router connected',
                style: theme.textTheme.labelMedium?.copyWith(color: colors.primary)),
            ]),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: _InfoValue(label: 'Router model',
                value: overview.model.isEmpty ? '—' : overview.model)),
              Expanded(child: _InfoValue(label: 'Gateway / LAN',
                value: findInterface('lan')?.ipv4Address ?? '—', alignEnd: true)),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: _InfoValue(label: 'Uptime',
                value: formatRouterUptime(overview.uptime))),
              Expanded(child: _InfoValue(label: 'Active interfaces',
                value: '$active / ${overview.interfaces.length}', alignEnd: true)),
            ]),
          ])),
          const SizedBox(height: 14),
          _Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text('Live throughput', style: theme.textTheme.titleLarge)),
              TextButton.icon(onPressed: onRefresh,
                icon: const Icon(Icons.speed, size: 17), label: const Text('Refresh')),
            ]),
            Text(traffic.isEmpty ? 'Interface counters unavailable' :
              traffic.map((item) => item.name).take(3).join(' · '),
              style: theme.textTheme.bodySmall),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(child: _RateTile(label: '↓ Download', value: _rate(rx),
                color: const Color(0xFF0F8B83))),
              const SizedBox(width: 10),
              Expanded(child: _RateTile(label: '↑ Upload', value: _rate(tx),
                color: const Color(0xFF059669))),
            ]),
            const SizedBox(height: 12),
            if (trafficHistory.isNotEmpty)
              SizedBox(height: 76, child: CustomPaint(
                painter: _TrafficPainter(
                  trafficHistory.values.first,
                  colors.primary,
                  colors.tertiary,
                ),
                child: const SizedBox.expand(),
              ))
            else
              Container(height: 54, alignment: Alignment.center,
                decoration: BoxDecoration(color: colors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(12)),
                child: Text('Waiting for traffic samples',
                  style: theme.textTheme.bodySmall)),
            const SizedBox(height: 4),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text('Live router counters', style: theme.textTheme.labelSmall),
              Text(traffic.isEmpty ? 'No samples' : 'Rates update automatically',
                style: theme.textTheme.labelSmall),
            ]),
          ])),
          const SizedBox(height: 18),
          Row(children: [
            Expanded(child: Text('Quick access', style: theme.textTheme.titleLarge)),
            Text('Open a section', style: theme.textTheme.bodySmall),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: _QuickAction(icon: Icons.devices_outlined,
              label: 'Devices', onTap: onManageDevices)),
            const SizedBox(width: 9),
            Expanded(child: _QuickAction(icon: Icons.wifi,
              label: 'Wi-Fi', onTap: onManageWifi)),
          ]),
          const SizedBox(height: 16),
          _Panel(child: Column(children: [
            Row(children: [
              Icon(Icons.devices, color: colors.primary),
              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${overview.clients.length} connected devices',
                  style: theme.textTheme.titleMedium),
                Text('DHCP leases and wireless associations',
                  style: theme.textTheme.bodySmall),
              ])),
              IconButton(onPressed: onManageDevices,
                icon: const Icon(Icons.chevron_right)),
            ]),
            const Divider(height: 20),
            Row(children: [
              Expanded(child: _MiniMetric(label: 'Memory used',
                value: memoryPercent == null ? '—' : '$memoryPercent%',
                progress: memoryPercent == null ? null : memoryPercent / 100)),
              const SizedBox(width: 12),
              Expanded(child: _MiniMetric(label: 'System load',
                value: load == null ? '—' : load.toStringAsFixed(2),
                progress: load == null ? null : (load / 4).clamp(0, 1).toDouble())),
            ]),
          ])),
          const SizedBox(height: 18),
          WrtSectionHeader(title: 'Wireless radios',
            trailing: TextButton(onPressed: onManageWifi, child: const Text('Manage'))),
          if (wirelessRadios.isEmpty)
            const WrtCard(child: ListTile(
              leading: Icon(Icons.wifi_off), title: Text('Wireless status unavailable'),
              subtitle: Text('Check router wireless RPC permissions.')))
          else
            for (final radio in wirelessRadios)
              WirelessRadioCard(radio: radio, busy: busy, compact: true,
                onToggle: (_) => onToggleRadio(radio)),
          const SizedBox(height: 18),
          WrtSectionHeader(title: 'Network interfaces'),
          NetworkInterfaceCard(interfaces: overview.interfaces, busy: busy,
            onRenewDhcp: onRenewDhcp, onToggleInterface: onToggleInterface),
        ],
      ),
    );
  }

  static String _rate(double bytes) {
    if (bytes >= 1024 * 1024) return '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB/s';
    if (bytes >= 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB/s';
    return '${bytes.toStringAsFixed(0)} B/s';
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(17),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: .7)),
    ),
    child: child,
  );
}

class _StatusDot extends StatelessWidget {
  const _StatusDot({required this.color});
  final Color color;
  @override
  Widget build(BuildContext context) => Container(width: 9, height: 9,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle));
}

class _InfoValue extends StatelessWidget {
  const _InfoValue({required this.label, required this.value, this.alignEnd = false});
  final String label, value;
  final bool alignEnd;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start,
    children: [
      Text(label, style: Theme.of(context).textTheme.labelSmall),
      const SizedBox(height: 4),
      Text(value, maxLines: 1, overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          fontFamily: 'monospace', fontWeight: FontWeight.w700)),
    ],
  );
}

class _RateTile extends StatelessWidget {
  const _RateTile({required this.label, required this.value, required this.color});
  final String label, value;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(13),
    decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(15)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: Theme.of(context).textTheme.labelMedium?.copyWith(color: color)),
      const SizedBox(height: 5),
      FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft,
        child: Text(value, style: Theme.of(context).textTheme.headlineSmall?.copyWith(
          fontWeight: FontWeight.w800, fontFamily: 'monospace'))),
    ]),
  );
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: onTap, icon: Icon(icon, size: 18), label: Text(label),
    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))),
  );
}

class _MiniMetric extends StatelessWidget {
  const _MiniMetric({required this.label, required this.value, required this.progress});
  final String label, value;
  final double? progress;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text(label, style: Theme.of(context).textTheme.labelSmall),
    const SizedBox(height: 4),
    Text(value, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
    const SizedBox(height: 7),
    ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(
      value: progress, minHeight: 6)),
  ]);
}

class _TrafficPainter extends CustomPainter {
  const _TrafficPainter(this.points, this.rxColor, this.txColor);
  final List<TrafficHistoryPoint> points;
  final Color rxColor, txColor;
  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) { return; }
    final maxValue = points.map((p) => p.rxBytesPerSecond + p.txBytesPerSecond)
      .fold<double>(1, (a, b) => a > b ? a : b);
    Path build(double Function(TrafficHistoryPoint) value) {
      final path = Path();
      for (var i = 0; i < points.length; i++) {
        final x = size.width * i / (points.length - 1);
        final y = size.height - (value(points[i]) / maxValue * size.height * .85) - 3;
        if (i == 0) { path.moveTo(x, y); } else { path.lineTo(x, y); }
      }
      return path;
    }
    canvas.drawPath(build((p) => p.rxBytesPerSecond),
      Paint()..color = rxColor..style = PaintingStyle.stroke..strokeWidth = 2.5..strokeCap = StrokeCap.round);
    canvas.drawPath(build((p) => p.txBytesPerSecond),
      Paint()..color = txColor..style = PaintingStyle.stroke..strokeWidth = 2..strokeCap = StrokeCap.round);
  }
  @override
  bool shouldRepaint(covariant _TrafficPainter oldDelegate) =>
    oldDelegate.points != points || oldDelegate.rxColor != rxColor || oldDelegate.txColor != txColor;
}
