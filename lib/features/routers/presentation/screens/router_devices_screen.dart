import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/wrt_components.dart';
import '../../data/router_overview_data_source.dart';
import '../../data/device_management_data_source.dart';

enum _DeviceSort { hostname, ipAddress, leaseTime }

class RouterDevicesScreen extends StatefulWidget {
  const RouterDevicesScreen({
    required this.overview,
    required this.staticDhcpLeases,
    required this.busy,
    required this.onSaveReservation,
    required this.onRemoveReservation,
    required this.onReserveClient,
    super.key,
  });

  final RouterOverview overview;
  final List<StaticDhcpLease> staticDhcpLeases;
  final bool busy;
  final Future<void> Function({
    StaticDhcpLease? existing,
    required String name,
    required String macAddress,
    required String ipAddress,
  }) onSaveReservation;
  final ValueChanged<StaticDhcpLease> onRemoveReservation;
  final ValueChanged<RouterClient> onReserveClient;

  @override
  State<RouterDevicesScreen> createState() => _RouterDevicesScreenState();
}

class _RouterDevicesScreenState extends State<RouterDevicesScreen> {
  final _searchController = TextEditingController();
  _DeviceSort _sort = _DeviceSort.hostname;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final clients = widget.overview.clients;
    final query = _searchController.text.trim().toLowerCase();
    final filtered = clients.where((client) {
      if (query.isEmpty) return true;
      return client.hostname.toLowerCase().contains(query) ||
          client.ipAddress.toLowerCase().contains(query) ||
          client.macAddress.toLowerCase().contains(query);
    }).toList()
      ..sort((a, b) {
        switch (_sort) {
          case _DeviceSort.hostname:
            final nameOrder = _displayName(a).toLowerCase().compareTo(
              _displayName(b).toLowerCase(),
            );
            return nameOrder != 0
                ? nameOrder
                : a.ipAddress.compareTo(b.ipAddress);
          case _DeviceSort.ipAddress:
            return a.ipAddress.compareTo(b.ipAddress);
          case _DeviceSort.leaseTime:
            final aExpiry = a.expiresIn ?? -1;
            final bExpiry = b.expiresIn ?? -1;
            return bExpiry.compareTo(aExpiry);
        }
      });

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        Text(
          'Connected devices',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 5),
        Text(
          '${clients.length} devices found from DHCP leases and Wi-Fi associations',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _searchController,
          onChanged: (_) => setState(() {}),
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Search hostname, IP or MAC address',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: query.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear search',
                    onPressed: () {
                      _searchController.clear();
                      setState(() {});
                    },
                    icon: const Icon(Icons.close),
                  ),
            border: const OutlineInputBorder(),
            isDense: true,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Text(
              '${filtered.length} shown',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const Spacer(),
            PopupMenuButton<_DeviceSort>(
              tooltip: 'Sort devices',
              initialValue: _sort,
              onSelected: (value) => setState(() => _sort = value),
              itemBuilder: (context) => const [
                PopupMenuItem(
                  value: _DeviceSort.hostname,
                  child: Text('Sort by name'),
                ),
                PopupMenuItem(
                  value: _DeviceSort.ipAddress,
                  child: Text('Sort by IP address'),
                ),
                PopupMenuItem(
                  value: _DeviceSort.leaseTime,
                  child: Text('Sort by lease time'),
                ),
              ],
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 6,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.sort, size: 18),
                    const SizedBox(width: 5),
                    Text(_sortLabel),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        WrtSectionHeader(
          title: 'Static DHCP reservations',
          subtitle: 'Keep selected devices on fixed IPv4 addresses',
          trailing: TextButton.icon(
            onPressed: widget.busy ? null : () => _editReservation(context),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Add'),
          ),
        ),
        if (widget.staticDhcpLeases.isEmpty)
          const WrtCard(
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.push_pin_outlined),
              title: Text('No static reservations'),
              subtitle: Text('Add a reservation to keep a device on the same LAN address.'),
            ),
          )
        else
          WrtCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var index = 0; index < widget.staticDhcpLeases.length; index++) ...[
                  if (index > 0) const Divider(height: 1, indent: 16),
                  ListTile(
                    title: Text(widget.staticDhcpLeases[index].name),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        WrtMonoText(widget.staticDhcpLeases[index].ipAddress),
                        WrtMonoText(widget.staticDhcpLeases[index].macAddress, fontSize: 11),
                      ],
                    ),
                    trailing: Wrap(
                      spacing: 0,
                      children: [
                        IconButton(
                          tooltip: 'Edit reservation',
                          onPressed: widget.busy ? null : () => _editReservation(
                            context,
                            existing: widget.staticDhcpLeases[index],
                          ),
                          icon: const Icon(Icons.edit_outlined),
                        ),
                        IconButton(
                          tooltip: 'Remove reservation',
                          onPressed: widget.busy ? null : () => _confirmRemove(
                            context,
                            widget.staticDhcpLeases[index],
                          ),
                          icon: const Icon(Icons.delete_outline),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        const SizedBox(height: 18),
        const WrtSectionHeader(
          title: 'Connected devices',
          subtitle: 'DHCP leases and active Wi-Fi stations when iwinfo is available',
        ),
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
        else if (filtered.isEmpty)
          const WrtCard(
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.search_off),
              title: Text('No matching devices'),
              subtitle: Text('Try a different hostname, IP or MAC address.'),
            ),
          )
        else
          WrtCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var index = 0; index < filtered.length; index++) ...[
                  if (index > 0) const Divider(height: 1, indent: 64),
                  _buildDeviceTile(context, filtered[index]),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Future<void> _editReservation(
    BuildContext context, {
    StaticDhcpLease? existing,
    RouterClient? suggested,
  }) async {
    final name = TextEditingController(
      text: existing?.name ?? suggested?.hostname ?? '',
    );
    final mac = TextEditingController(
      text: existing?.macAddress ?? suggested?.macAddress ?? '',
    );
    final ip = TextEditingController(
      text: existing?.ipAddress ?? suggested?.ipAddress ?? '',
    );
    final values = await showDialog<({String name, String mac, String ip})>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(existing == null ? 'Add static reservation' : 'Edit reservation'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Device name / note',
                  hintText: 'Living room TV',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: mac,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                  labelText: 'MAC address',
                  hintText: 'AA:BB:CC:DD:EE:FF',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ip,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Reserved IPv4 address',
                  hintText: '192.168.1.50',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, (
              name: name.text,
              mac: mac.text,
              ip: ip.text,
            )),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    name.dispose();
    mac.dispose();
    ip.dispose();
    if (values == null || !mounted) return;
    await widget.onSaveReservation(
      existing: existing,
      name: values.name,
      macAddress: values.mac,
      ipAddress: values.ip,
    );
  }

  Future<void> _confirmRemove(
    BuildContext context,
    StaticDhcpLease lease,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove reservation?'),
        content: Text('Remove the fixed address for "${lease.name}"? The device will return to dynamic DHCP assignment.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed == true) widget.onRemoveReservation(lease);
  }

  Widget _buildDeviceTile(BuildContext context, RouterClient client) {
    final expiry = client.expiresIn;
    final theme = Theme.of(context);
    StaticDhcpLease? reservation;
    for (final lease in widget.staticDhcpLeases) {
      if (lease.macAddress.toUpperCase() == client.macAddress.toUpperCase()) {
        reservation = lease;
        break;
      }
    }
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 6,
      ),
      leading: CircleAvatar(
        backgroundColor: theme.colorScheme.surfaceContainerHigh,
        child: const Icon(Icons.devices_outlined),
      ),
      title: Text(_displayName(client)),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 4),
          WrtMonoText(client.ipAddress.isEmpty ? 'IP unavailable' : client.ipAddress),
          const SizedBox(height: 2),
          WrtMonoText(
            client.macAddress.isEmpty ? 'MAC unavailable' : client.macAddress,
            fontSize: 11,
          ),
          const SizedBox(height: 5),
          Text(
            '${client.connectionType}${client.signalDbm == null ? '' : ' · ${client.signalDbm} dBm'}',
            style: theme.textTheme.labelSmall?.copyWith(
              color: client.connectionType == 'Wi-Fi'
                  ? theme.colorScheme.primary
                  : theme.colorScheme.onSurfaceVariant,
            ),
          ),
          if (reservation != null) ...[
            const SizedBox(height: 3),
            Text(
              'Static IP reserved · ${reservation.ipAddress}',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 3),
          Text(
            _leaseLabel(expiry),
            style: theme.textTheme.labelSmall?.copyWith(
              color: expiry == null
                  ? theme.colorScheme.onSurfaceVariant
                  : expiry <= 0
                  ? theme.colorScheme.error
                  : theme.colorScheme.primary,
            ),
          ),
        ],
      ),
      isThreeLine: true,
      trailing: reservation != null
          ? Tooltip(
              message: 'Static reservation: ${reservation.ipAddress}',
              child: Icon(Icons.push_pin, color: theme.colorScheme.primary),
            )
          : client.macAddress.isNotEmpty && client.ipAddress.isNotEmpty
              ? IconButton(
                  tooltip: 'Create static reservation',
                  onPressed: widget.busy
                      ? null
                      : () => widget.onReserveClient(client),
                  icon: const Icon(Icons.push_pin_outlined),
                )
              : null,
    );
  }

  String get _sortLabel => switch (_sort) {
    _DeviceSort.hostname => 'Name',
    _DeviceSort.ipAddress => 'IP address',
    _DeviceSort.leaseTime => 'Lease time',
  };

  String _displayName(RouterClient client) =>
      client.hostname.trim().isEmpty ? 'Unknown device' : client.hostname.trim();

  String _leaseLabel(int? seconds) {
    if (seconds == null) return 'Lease time unavailable';
    if (seconds <= 0) return 'Lease expired';
    final days = seconds ~/ 86400;
    final hours = (seconds % 86400) ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    if (days > 0) return 'Lease: ${days}d ${hours}h remaining';
    if (hours > 0) return 'Lease: ${hours}h ${minutes}m remaining';
    if (minutes > 0) return 'Lease: ${minutes}m remaining';
    return 'Lease: less than a minute remaining';
  }
}
