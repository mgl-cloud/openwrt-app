import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_picker/file_picker.dart';

import '../../../../core/design_system/wrt_components.dart';
import '../../application/router_controller.dart';
import '../../data/router_management_data_source.dart';

class RouterManagementScreen extends ConsumerWidget {
  const RouterManagementScreen({required this.state, super.key});
  final RouterState state;

  RouterController _controller(WidgetRef ref) =>
      ref.read(routerControllerProvider.notifier);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    UciSection? findSystem(String type) {
      for (final item in state.systemSections) {
        if (item.type == type) {
          return item;
        }
      }
      return null;
    }
    final system = findSystem('system');
    final ntp = findSystem('timeserver');
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        Text('Network & services', style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 5),
        Text('Firewall, WAN/LAN, traffic and system configuration',
          style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: 18),
        _header(context, 'Traffic monitor', Icons.monitor_heart_outlined,
          IconButton(onPressed: state.busy ? null : _controller(ref).refreshTraffic,
            icon: const Icon(Icons.refresh))),
        WrtCard(child: state.traffic.isEmpty
          ? const Text('Waiting for interface counters...')
          : Column(children: [
              for (final item in state.traffic) ...[
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(item.name),
                  subtitle: Text(
                    '↓ ${_bytes(item.rxBytes)} total  ·  ↑ ${_bytes(item.txBytes)} total\n'
                    '↓ ${_bytes((state.trafficRates[item.name]?.rxBytesPerSecond ?? 0).round())}/s  ·  '
                    '↑ ${_bytes((state.trafficRates[item.name]?.txBytesPerSecond ?? 0).round())}/s',
                  ),
                ),
                if (state.trafficHistory[item.name] case final points? when points.length > 1)
                  SizedBox(
                    height: 84,
                    width: double.infinity,
                    child: CustomPaint(
                      painter: _TrafficHistoryPainter(
                        points,
                        Theme.of(context).colorScheme.primary,
                        Theme.of(context).colorScheme.tertiary,
                      ),
                    ),
                  ),
              ],
              const SizedBox(height: 6),
              Text('Live rates and the last five minutes of samples (5-second polling).',
                style: Theme.of(context).textTheme.bodySmall),
            ])),
        const SizedBox(height: 18),
        _header(context, 'Firewall rules', Icons.shield_outlined,
          IconButton(onPressed: state.busy ? null : () => _editFirewall(context, ref, 'rule'),
            icon: const Icon(Icons.add))),
        _firewallList(context, ref, state.firewallRules),
        const SizedBox(height: 12),
        _header(context, 'Port forwarding', Icons.swap_horiz,
          IconButton(onPressed: state.busy ? null : () => _editFirewall(context, ref, 'redirect'),
            icon: const Icon(Icons.add))),
        _firewallList(context, ref, state.firewallRedirects),
        const SizedBox(height: 18),
        _header(context, 'WAN / LAN interfaces', Icons.account_tree_outlined),
        if (state.networkSections.isEmpty)
          const WrtCard(child: Text('Network configuration is unavailable or access is denied.'))
        else
          for (final item in state.networkSections)
            WrtCard(padding: EdgeInsets.zero, child: ListTile(
              title: Text(item.name),
              subtitle: Text('Protocol: ${item.options['proto']?.toString() ?? 'unknown'}  ·  IP: ${_value(item.options['ipaddr'])}'),
              trailing: const Icon(Icons.edit_outlined),
              onTap: state.busy ? null : () => _editNetwork(context, ref, item))),
        const SizedBox(height: 18),
        _header(context, 'DHCP server', Icons.dns_outlined),
        if (state.dhcpSections.isEmpty)
          const WrtCard(child: Text('No DHCP server sections were returned by the router.'))
        else
          for (final section in state.dhcpSections)
            WrtCard(padding: EdgeInsets.zero, child: ListTile(
              title: Text(section.options['interface']?.toString() ?? section.name),
              subtitle: Text(
                'Pool: ${section.options['start']?.toString() ?? 'default'} + '
                '${section.options['limit']?.toString() ?? 'default'} · Lease: '
                '${section.options['leasetime']?.toString() ?? 'default'} · '
                '${section.options['ignore'] == '1' ? 'Disabled' : 'Enabled'}',
              ),
              trailing: const Icon(Icons.edit_outlined),
              onTap: state.busy ? null : () => _editDhcpServer(context, ref, section),
            )),
        const SizedBox(height: 18),
        _header(context, 'Hostname, time & NTP', Icons.schedule),
        WrtCard(padding: EdgeInsets.zero, child: ListTile(
          title: Text(system?.options['hostname']?.toString() ?? 'System settings unavailable'),
          subtitle: Text('Zone: ${system?.options['zonename']?.toString() ?? '—'}'),
          trailing: const Icon(Icons.edit_outlined),
          onTap: state.busy || system == null ? null : () => _editSystem(context, ref, system, ntp))),
        const SizedBox(height: 18),
        _header(context, 'WireGuard & SQM', Icons.extension_outlined),
        WrtCard(child: Column(children: [
          _service('WireGuard', state.wireguardSections.length),
          for (final iface in (state.overview?.interfaces ?? const []).where((item) => item.protocol == 'wireguard'))
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(iface.name),
              subtitle: Text(iface.isUp ? 'Interface up' : 'Interface down'),
              value: iface.isUp,
              onChanged: state.busy ? null : (enabled) async {
                final message = await _controller(ref).setInterfaceEnabled(iface, enabled);
                if (message != null && context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
                }
              },
            ),
          const Divider(),
          _service('SQM QoS', state.sqmSections.length),
          for (final section in state.sqmSections)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(section.options['interface']?.toString() ?? section.name),
              subtitle: const Text('SQM queue'),
              value: section.options['enabled'] == '1' || section.options['enabled'] == true,
              onChanged: state.busy ? null : (enabled) async {
                final message = await _controller(ref).setSqmEnabled(section, enabled);
                if (message != null && context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
                }
              },
            ),
          const SizedBox(height: 8),
          const Text('WireGuard interfaces use network.interface up/down. SQM toggles update the existing UCI queue configuration.'),
        ])),
        const SizedBox(height: 18),
        _header(context, 'Backup, restore & firmware', Icons.system_update_alt),
        WrtCard(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Export or restore the router configuration archive. Restore validates the archive before applying it and rebooting.'),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              OutlinedButton.icon(
                onPressed: state.busy ? null : () async {
                  final bytes = await _controller(ref).exportConfigurationBackup();
                  if (bytes == null || !context.mounted) {
                    return;
                  }
                  final saved = await FilePicker.saveFile(
                    fileName: 'openwrt-backup.tar.gz',
                    bytes: bytes,
                  );
                  if (saved != null && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Backup exported')),
                    );
                  }
                },
                icon: const Icon(Icons.download_outlined),
                label: const Text('Export backup'),
              ),
              OutlinedButton.icon(
                onPressed: state.busy ? null : () async {
                  final file = await FilePicker.pickFile(
                    type: FileType.custom,
                    allowedExtensions: ['gz'],
                  );
                  if (file == null) {
                    return;
                  }
                  final listing = await _controller(ref)
                      .validateConfigurationRestore(file.readAsByteStream());
                  if (listing == null || !context.mounted) {
                    return;
                  }
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Restore this backup?'),
                      content: SingleChildScrollView(child: Text(listing)),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('Cancel')),
                        FilledButton(onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('Restore and reboot')),
                      ],
                    ),
                  );
                  if (confirmed == true && context.mounted) {
                    final message = await _controller(ref).applyConfigurationRestore();
                    if (message != null && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
                    }
                  }
                },
                icon: const Icon(Icons.restore),
                label: const Text('Restore backup'),
              ),
              OutlinedButton.icon(
                onPressed: state.busy ? null : () async {
                  final file = await FilePicker.pickFile(
                    type: FileType.any,
                  );
                  if (file == null) {
                    return;
                  }
                  final result = await _controller(ref).validateFirmwareImage(file.readAsByteStream());
                  if (result == null || !context.mounted) {
                    return;
                  }
                  final keep = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Flash firmware?'),
                      content: Text('$result\n\nDo not power off the router during the upgrade.'),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(ctx, null),
                          child: const Text('Cancel')),
                        TextButton(onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('Flash without keeping settings')),
                        FilledButton(onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('Keep settings and flash')),
                      ],
                    ),
                  );
                  if (keep != null && context.mounted) {
                    final message = await _controller(ref).startFirmwareUpgrade(keepSettings: keep);
                    if (message != null && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
                    }
                  }
                },
                icon: const Icon(Icons.system_update_alt),
                label: const Text('Upload & flash firmware'),
              ),
            ]),
            const SizedBox(height: 8),
            Text(
              'Firmware is checked by OpenWrt before flashing. The router may become unreachable during reboot; wait several minutes before reconnecting.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        )),
      ],
    );
  }

  Widget _header(BuildContext context, String title, IconData icon, [Widget? action]) =>
    Padding(padding: const EdgeInsets.only(bottom: 8), child: Row(children: [
      Icon(icon, size: 19, color: Theme.of(context).colorScheme.primary),
      const SizedBox(width: 8),
      Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
      ?action,
    ]));

  Widget _firewallList(BuildContext context, WidgetRef ref, List<UciSection> items) {
    if (items.isEmpty) {
      return const WrtCard(child: Text('No custom entries configured.'));
    }
    return WrtCard(padding: EdgeInsets.zero, child: Column(children: [
      for (var i = 0; i < items.length; i++) ...[
        if (i > 0) const Divider(height: 1),
        ListTile(
          title: Text(items[i].options['name']?.toString().isNotEmpty == true
            ? items[i].options['name'].toString() : items[i].name),
          subtitle: Text('${items[i].options['src']?.toString() ?? 'any'} → ${items[i].options['dest']?.toString() ?? 'any'} · ${items[i].options['proto']?.toString() ?? 'all'}'),
          onTap: state.busy ? null : () => _editFirewall(context, ref, items[i].type, items[i]),
          trailing: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 0,
            children: [
              Switch(
                value: items[i].options['enabled'] != '0' &&
                    items[i].options['enabled'] != 0 &&
                    items[i].options['enabled'] != false,
                onChanged: state.busy ? null : (enabled) async {
                  final message = await _controller(ref).saveFirewallEntry(
                    existing: items[i],
                    type: items[i].type,
                    values: {'enabled': enabled ? '1' : '0'},
                  );
                  if (message != null && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
                  }
                },
              ),
              IconButton(
                tooltip: 'Delete firewall entry',
                icon: const Icon(Icons.delete_outline),
                onPressed: state.busy ? null : () async {
                  final yes = await showDialog<bool>(context: context, builder: (ctx) =>
                    AlertDialog(title: const Text('Delete firewall entry?'),
                      content: Text('Delete ${items[i].name}?'),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
                      ]));
                  if (yes == true && context.mounted) {
                    final message = await _controller(ref).removeFirewallEntry(items[i]);
                    if (message != null && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
                    }
                  }
                },
              ),
            ],
          ),
        ),
      ],
    ]));
  }

  Future<void> _editFirewall(BuildContext context, WidgetRef ref, String type,
      [UciSection? existing]) async {
    final options = existing?.options ?? const <String, dynamic>{};
    final name = TextEditingController(text: options['name']?.toString() ?? '');
    final src = TextEditingController(text: options['src']?.toString() ?? 'wan');
    final dest = TextEditingController(text: options['dest']?.toString() ?? 'lan');
    final proto = TextEditingController(text: options['proto']?.toString() ?? 'tcp');
    final port = TextEditingController(text: (options[type == 'redirect' ? 'src_dport' : 'dest_port'] ?? '').toString());
    final ip = TextEditingController(text: options['dest_ip']?.toString() ?? '');
    final targetPort = TextEditingController(text: options['dest_port']?.toString() ?? '');
    final target = TextEditingController(text: options['target']?.toString() ?? (type == 'redirect' ? 'DNAT' : 'ACCEPT'));
    final save = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(existing == null ? (type == 'redirect' ? 'Add port forward' : 'Add firewall rule') : 'Edit firewall entry'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        _field(name, 'Name'), _field(src, 'Source zone'), _field(dest, 'Destination zone'),
        _field(proto, 'Protocol'), _field(port, type == 'redirect' ? 'External port' : 'Destination port'),
        if (type == 'redirect') ...[_field(ip, 'Internal IPv4 address'), _field(targetPort, 'Internal port')],
        _field(target, 'Target'),
      ])),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
      ]));
    if (save == true && context.mounted) {
      final values = <String, dynamic>{
        'name': name.text.trim(), 'src': src.text.trim(), 'dest': dest.text.trim(),
        'proto': proto.text.trim(), 'target': target.text.trim(),
        if (type == 'redirect') 'src_dport': port.text.trim() else 'dest_port': port.text.trim(),
        if (type == 'redirect') 'dest_ip': ip.text.trim(),
        if (type == 'redirect') 'dest_port': targetPort.text.trim(),
      };
      final message = await _controller(ref).saveFirewallEntry(existing: existing, type: type, values: values);
      if (message != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      }
    }
    name.dispose(); src.dispose(); dest.dispose(); proto.dispose(); port.dispose();
    ip.dispose(); targetPort.dispose(); target.dispose();
  }

  Future<void> _editNetwork(BuildContext context, WidgetRef ref, UciSection section) async {
    final ip = TextEditingController(text: _value(section.options['ipaddr']));
    final mask = TextEditingController(text: _value(section.options['netmask']));
    final gateway = TextEditingController(text: _value(section.options['gateway']));
    final dns = TextEditingController(text: _value(section.options['dns'], ','));
    final pppoeUser = TextEditingController(text: section.options['username']?.toString() ?? '');
    final pppoePassword = TextEditingController(text: section.options['password']?.toString() ?? '');
    var protocol = section.options['proto']?.toString() ?? 'dhcp';
    final save = await showDialog<bool>(context: context, builder: (ctx) =>
      StatefulBuilder(builder: (ctx, setState) => AlertDialog(
        title: Text('Configure ${section.name}'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          DropdownButtonFormField<String>(initialValue: protocol,
            decoration: const InputDecoration(labelText: 'Protocol'),
            items: const ['dhcp', 'static', 'pppoe', 'none'].map((v) =>
              DropdownMenuItem(value: v, child: Text(v))).toList(),
            onChanged: (v) {
              if (v != null) {
                setState(() => protocol = v);
              }
            }),
          if (protocol == 'static') ...[
            _field(ip, 'IPv4 address'), _field(mask, 'Netmask'),
            _field(gateway, 'Gateway'),
          ],
          if (protocol == 'pppoe') ...[
            _field(pppoeUser, 'PPPoE username'),
            _field(pppoePassword, 'PPPoE password', obscureText: true),
          ],
          if (protocol == 'static' || protocol == 'dhcp' || protocol == 'pppoe')
            _field(dns, 'Custom DNS servers, comma separated'),
          const Text('Changing LAN addressing can disconnect this device.'),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Apply')),
        ])));
    if (save == true && context.mounted) {
      final message = await _controller(ref).saveNetworkInterface(
        section: section.name, protocol: protocol,
        ipAddress: ip.text, netmask: mask.text, gateway: gateway.text,
        pppoeUsername: pppoeUser.text, pppoePassword: pppoePassword.text,
        dns: dns.text.split(',').map((v) => v.trim()).where((v) => v.isNotEmpty).toList());
      if (message != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      }
    }
    ip.dispose(); mask.dispose(); gateway.dispose(); dns.dispose();
    pppoeUser.dispose(); pppoePassword.dispose();
  }

  Future<void> _editDhcpServer(
    BuildContext context,
    WidgetRef ref,
    UciSection section,
  ) async {
    final start = TextEditingController(text: section.options['start']?.toString() ?? '100');
    final limit = TextEditingController(text: section.options['limit']?.toString() ?? '150');
    final leaseTime = TextEditingController(text: section.options['leasetime']?.toString() ?? '12h');
    var enabled = section.options['ignore'] != '1' && section.options['ignore'] != 1;
    final values = await showDialog<({String start, String limit, String leaseTime, bool enabled})>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text('DHCP server · ${section.options['interface']?.toString() ?? section.name}'),
          content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Enable DHCP service'),
              value: enabled,
              onChanged: (value) => setDialogState(() => enabled = value),
            ),
            _field(start, 'Pool start offset'),
            _field(limit, 'Pool size'),
            _field(leaseTime, 'Lease time (e.g. 12h, 1d, infinite)'),
            const SizedBox(height: 8),
            Text(
              'Pool offsets are relative to the interface subnet. The router validates the final address range.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, (
              start: start.text, limit: limit.text, leaseTime: leaseTime.text, enabled: enabled,
            )), child: const Text('Save')),
          ],
        ),
      ),
    );
    start.dispose();
    limit.dispose();
    leaseTime.dispose();
    if (values == null || !context.mounted) return;
    final message = await _controller(ref).saveDhcpServer(
      section: section,
      start: values.start,
      limit: values.limit,
      leaseTime: values.leaseTime,
      enabled: values.enabled,
    );
    if (message != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _editSystem(BuildContext context, WidgetRef ref,
      UciSection system, UciSection? ntp) async {
    final host = TextEditingController(text: system.options['hostname']?.toString() ?? '');
    final timezone = TextEditingController(text: system.options['timezone']?.toString() ?? 'UTC');
    final zone = TextEditingController(text: system.options['zonename']?.toString() ?? 'UTC');
    final servers = TextEditingController(text: _value(ntp?.options['server'], ','));
    final save = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('System settings'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        _field(host, 'Hostname'), _field(timezone, 'Timezone'), _field(zone, 'Zone name'),
        _field(servers, 'NTP servers, comma separated'),
      ])),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
      ]));
    if (save == true && context.mounted) {
      final message = await _controller(ref).saveSystemSettings(
        section: system.name, hostname: host.text, timezone: timezone.text,
        zonename: zone.text, ntpServers: servers.text.split(',').map((v) => v.trim()).where((v) => v.isNotEmpty).toList());
      if (message != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      }
    }
    host.dispose(); timezone.dispose(); zone.dispose(); servers.dispose();
  }

  Widget _service(String name, int count) => ListTile(
    contentPadding: EdgeInsets.zero, title: Text(name),
    subtitle: Text(count == 0 ? 'Not installed or not accessible' : '$count UCI sections detected'),
    leading: Icon(count == 0 ? Icons.extension_outlined : Icons.check_circle_outline));

  Widget _field(TextEditingController controller, String label, {bool obscureText = false}) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: TextField(controller: controller, obscureText: obscureText,
      decoration: InputDecoration(labelText: label, border: const OutlineInputBorder())));

  String _value(dynamic value, [String separator = ' ']) =>
    value is List ? value.join(separator) : value?.toString() ?? '—';

  String _bytes(int value) {
    if (value < 1024) {
      return '$value B';
    }
    if (value < 1048576) {
      return '${(value / 1024).toStringAsFixed(1)} KB';
    }
    if (value < 1073741824) {
      return '${(value / 1048576).toStringAsFixed(1)} MB';
    }
    return '${(value / 1073741824).toStringAsFixed(2)} GB';
  }

}


class _TrafficHistoryPainter extends CustomPainter {
  const _TrafficHistoryPainter(this.points, this.rxColor, this.txColor);

  final List<TrafficHistoryPoint> points;
  final Color rxColor;
  final Color txColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2 || size.width <= 0 || size.height <= 0) {
      return;
    }
    final maxRate = points.fold<double>(1, (value, point) {
      final current = point.rxBytesPerSecond > point.txBytesPerSecond
          ? point.rxBytesPerSecond : point.txBytesPerSecond;
      return current > value ? current : value;
    });
    void draw(bool receive, Color color) {
      final path = Path();
      for (var i = 0; i < points.length; i++) {
        final rate = receive
            ? points[i].rxBytesPerSecond
            : points[i].txBytesPerSecond;
        final x = i * size.width / (points.length - 1);
        final y = size.height - (rate / maxRate) * (size.height - 4) - 2;
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(path, Paint()
        ..color = color
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round);
    }
    draw(true, rxColor);
    draw(false, txColor);
  }

  @override
  bool shouldRepaint(covariant _TrafficHistoryPainter oldDelegate) =>
      oldDelegate.points != points ||
      oldDelegate.rxColor != rxColor ||
      oldDelegate.txColor != txColor;
}

