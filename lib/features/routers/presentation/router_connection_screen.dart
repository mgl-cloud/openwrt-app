import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design_system/wrt_components.dart';
import '../../settings/presentation/theme_settings_screen.dart';
import '../../wireless/data/wireless_data_source.dart';
import '../application/router_controller.dart';
import 'widgets/router_picker_sheet.dart';
import 'widgets/router_profile_dialog.dart';
import '../domain/router_profile.dart';
import '../data/router_overview_data_source.dart';
import '../data/device_management_data_source.dart';
import 'screens/router_dashboard_screen.dart';
import 'screens/router_devices_screen.dart';
import 'screens/router_system_screen.dart';
import 'screens/router_wifi_screen.dart';
import 'screens/router_management_screen.dart';

class RouterConnectionScreen extends ConsumerStatefulWidget {
  const RouterConnectionScreen({super.key});

  @override
  ConsumerState<RouterConnectionScreen> createState() =>
      _RouterConnectionScreenState();
}

class _RouterConnectionScreenState
    extends ConsumerState<RouterConnectionScreen> {

  RouterController get _controller =>
      ref.read(routerControllerProvider.notifier);

  Future<void> _addRouter() async {
    final profile = await showDialog<RouterProfile>(
      context: context,
      builder: (_) => const RouterProfileDialog(),
    );
    if (profile == null || !mounted) return;
    try {
      await _controller.saveProfile(profile);
      if (mounted) _showMessage('Router profile saved securely');
    } catch (error) {
      if (mounted) _showMessage('Could not save router: $error');
    }
  }

  Future<void> _editRouter(RouterProfile profile) async {
    final updated = await showDialog<RouterProfile>(
      context: context,
      builder: (_) => RouterProfileDialog(profile: profile),
    );
    if (updated == null || !mounted) return;
    try {
      await _controller.saveProfile(updated);
      if (mounted) {
        _showMessage('Router profile updated. Reconnect to use changed credentials or address.');
      }
    } catch (error) {
      if (mounted) _showMessage('Could not update router: $error');
    }
  }

  Future<void> _connect(RouterProfile profile) async {
    await _controller.connect(profile);
    if (!mounted) return;
    final state = ref.read(routerControllerProvider);
    if (state.isConnected) _showMessage('Connected to ${profile.name}');
  }

  Future<void> _editWirelessRadio(WirelessRadio radio) async {
    final channel = TextEditingController(text: radio.channel.isEmpty ? 'auto' : radio.channel);
    final bandwidth = TextEditingController(text: radio.bandwidth);
    final country = TextEditingController(text: radio.country);
    final band = TextEditingController(text: radio.band);
    final values = await showDialog<({String channel, String bandwidth, String country, String band})>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Radio settings · ${radio.device}'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              controller: channel,
              decoration: const InputDecoration(
                labelText: 'Channel',
                helperText: 'Use auto or a channel number; hardware and country rules apply.',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: bandwidth,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'Channel width / mode (htmode)',
                helperText: 'Examples: HT20, VHT80, HE80, HE160, EHT320',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: band,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'Frequency band (optional)',
                helperText: '2g, 5g, 6g or 60g; blank keeps the current band.',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: country,
              textCapitalization: TextCapitalization.characters,
              maxLength: 2,
              decoration: const InputDecoration(
                labelText: 'Country code (optional)',
                helperText: 'Two-letter ISO code, for example JP or US.',
              ),
            ),
            Text(
              'Applying radio settings reloads Wi-Fi and may disconnect wireless clients. The router driver validates channel availability for the selected country and hardware.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, (
              channel: channel.text,
              bandwidth: bandwidth.text,
              country: country.text,
              band: band.text,
            )),
            child: const Text('Apply'),
          ),
        ],
      ),
    );
    channel.dispose();
    bandwidth.dispose();
    country.dispose();
    band.dispose();
    if (values == null || !mounted) return;
    final message = await _controller.updateWirelessRadioSettings(
      radio,
      channel: values.channel,
      bandwidth: values.bandwidth,
      country: values.country,
      band: values.band,
    );
    if (message != null && mounted) _showMessage(message);
  }

  Future<void> _editWirelessSecurity(
    WirelessInterface wirelessInterface,
  ) async {
    const encryptionOptions = <String, String>{
      'none': 'Open (no password)',
      'psk2': 'WPA2-Personal',
      'sae': 'WPA3-Personal',
      'sae-mixed': 'WPA2/WPA3 mixed',
    };
    final selectedEncryption = encryptionOptions.containsKey(
      wirelessInterface.encryption,
    )
        ? wirelessInterface.encryption
        : 'psk2';
    final passwordController = TextEditingController();
    final ssidController = TextEditingController(text: wirelessInterface.ssid);
    var encryption = selectedEncryption;
    var obscurePassword = true;
    final settings = await showDialog<({String encryption, String password})>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Wi-Fi network settings'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                wirelessInterface.ssid,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 14),
              TextField(
                controller: ssidController,
                autofocus: true,
                maxLength: 32,
                decoration: const InputDecoration(labelText: 'Network name (SSID)'),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: encryption,
                decoration: const InputDecoration(labelText: 'Security'),
                items: encryptionOptions.entries
                    .map(
                      (entry) => DropdownMenuItem(
                        value: entry.key,
                        child: Text(entry.value),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value != null) {
                    setDialogState(() => encryption = value);
                  }
                },
              ),
              if (encryption != 'none') ...[
                const SizedBox(height: 12),
                TextField(
                  controller: passwordController,
                  autofocus: true,
                  obscureText: obscurePassword,
                  decoration: InputDecoration(
                    labelText: 'Wi-Fi password',
                    helperText:
                        '8–63 UTF-8 bytes, or 64 hexadecimal characters',
                    suffixIcon: IconButton(
                      onPressed: () => setDialogState(
                        () => obscurePassword = !obscurePassword,
                      ),
                      icon: Icon(
                        obscurePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Text(
                'Applying changes reloads Wi-Fi. Devices on this network may disconnect.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop((
                encryption: encryption,
                password: encryption == 'none'
                    ? ''
                    : passwordController.text,
              )),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    passwordController.dispose();
    final ssid = ssidController.text;
    ssidController.dispose();
    if (settings == null || !mounted) return;
    final message = await _controller.updateWirelessSettings(
      wirelessInterface,
      ssid: ssid,
      encryption: settings.encryption,
      password: settings.password,
    );
    if (message != null && mounted) _showMessage(message);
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
        title: Text(
          existing == null ? 'Add static reservation' : 'Edit reservation',
        ),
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
    final message = await _controller.saveStaticDhcpLease(
      existing: existing,
      name: values.name,
      macAddress: values.mac,
      ipAddress: values.ip,
    );
    if (message != null && mounted) _showMessage(message);
  }

  Future<void> _renewDhcpLease(RouterInterface networkInterface) async {
    final message = await _controller.renewDhcpLease(networkInterface);
    if (message != null && mounted) _showMessage(message);
  }

  Future<void> _confirmInterfaceToggle(
    RouterInterface networkInterface,
  ) async {
    final enabling = !networkInterface.isUp;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(enabling ? 'Enable interface?' : 'Disable interface?'),
        content: Text(
          'Change ${networkInterface.name} to ${enabling ? "up" : "down"}? '
          'Disabling a LAN or management interface can disconnect this app '
          'and make the router temporarily unreachable.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(enabling ? 'Enable' : 'Disable'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final message = await _controller.setInterfaceEnabled(
      networkInterface,
      enabling,
    );
    if (message != null && mounted) _showMessage(message);
  }

  Future<void> _setWirelessEnabled(
    WirelessRadio radio,
    bool enabled,
  ) async {
    final message = await _controller.setWirelessEnabled(radio, enabled);
    if (message != null && mounted) _showMessage(message);
  }

  Future<void> _disconnect() async {
    await _controller.disconnect();
    if (mounted) _showMessage('Disconnected from router');
  }

  Future<void> _confirmReboot() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Reboot router?'),
        content: const Text('The router will restart and all connected devices may temporarily lose network access.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Reboot')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final message = await _controller.rebootRouter();
    if (message != null && mounted) _showMessage(message);
  }

  Future<void> _remove(RouterProfile profile) async {
    await _controller.deleteProfile(profile.id);
  }

  Future<void> _showRouterPicker() async {
    final profiles = ref.read(routerControllerProvider).profiles;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => RouterPickerSheet(
        profiles: profiles,
        onConnect: _connect,
        onAdd: _addRouter,
        onRemove: _remove,
        onEdit: _editRouter,
      ),
    );
  }

  Future<void> _openThemeSettings() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const ThemeSettingsScreen(),
      ),
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(routerControllerProvider);
    final connected = state.isConnected;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.router_outlined,
                color: Theme.of(context).colorScheme.onPrimaryContainer,
                size: 21,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(state.connectedName ?? 'WrtPulse'),
                  Text(
                    connected ? 'OpenWrt router' : 'Router manager',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Theme & appearance',
            onPressed: _openThemeSettings,
            icon: const Icon(Icons.palette_outlined),
          ),
          if (connected)
            IconButton(
              tooltip: 'Refresh router',
              onPressed: state.busy ? null : _controller.refresh,
              icon: const Icon(Icons.refresh),
            ),
          IconButton(
            tooltip: connected ? 'Switch router' : 'Add router',
            onPressed: connected ? _showRouterPicker : _addRouter,
            icon: Icon(connected ? Icons.swap_horiz : Icons.add),
          ),
        ],
      ),
      body: state.loading
          ? const Center(child: CircularProgressIndicator())
          : connected
              ? _buildConnectedPage(state)
              : _buildRouterPickerPage(state),
      bottomNavigationBar: connected
          ? NavigationBar(
              selectedIndex: state.selectedTab,
              onDestinationSelected: _controller.selectTab,
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.dashboard_outlined),
                  selectedIcon: Icon(Icons.dashboard),
                  label: 'Status',
                ),
                NavigationDestination(
                  icon: Icon(Icons.devices_outlined),
                  selectedIcon: Icon(Icons.devices),
                  label: 'Devices',
                ),
                NavigationDestination(
                  icon: Icon(Icons.wifi_outlined),
                  selectedIcon: Icon(Icons.wifi),
                  label: 'Wi-Fi',
                ),
                NavigationDestination(
                  icon: Icon(Icons.settings_outlined),
                  selectedIcon: Icon(Icons.settings),
                  label: 'System',
                ),
                NavigationDestination(
                  icon: Icon(Icons.tune_outlined),
                  selectedIcon: Icon(Icons.tune),
                  label: 'Manage',
                ),
              ],
            )
          : null,
    );
  }

  Widget _buildConnectedPage(RouterState state) {
    final overview = state.overview!;
    return Column(
      children: [
        if (state.busy) const LinearProgressIndicator(minHeight: 2),
        if (state.error != null) _errorBanner(state.error!),
        Expanded(
          child: IndexedStack(
            index: state.selectedTab,
            children: [
              RouterDashboardScreen(
                overview: overview,
                connectedName: state.connectedName ?? 'OpenWrt',
                wirelessRadios: state.wirelessRadios,
                traffic: state.traffic,
                trafficRates: state.trafficRates,
                trafficHistory: state.trafficHistory,
                busy: state.busy,
                onRefresh: _controller.refresh,
                onManageWifi: () => _controller.selectTab(2),
                onManageDevices: () => _controller.selectTab(1),
                onToggleRadio: (radio) =>
                    _setWirelessEnabled(radio, !radio.enabled),
                onRenewDhcp: _renewDhcpLease,
                onToggleInterface: _confirmInterfaceToggle,
              ),
              RouterDevicesScreen(
                overview: overview,
                staticDhcpLeases: state.staticDhcpLeases,
                busy: state.busy,
                onSaveReservation: ({
                  existing,
                  required name,
                  required macAddress,
                  required ipAddress,
                }) async {
                  final message = await _controller.saveStaticDhcpLease(
                    existing: existing,
                    name: name,
                    macAddress: macAddress,
                    ipAddress: ipAddress,
                  );
                  if (message != null && mounted) _showMessage(message);
                },
                onReserveClient: (client) => _editReservation(
                  context,
                  suggested: client,
                ),
                onRemoveReservation: (lease) async {
                  final message = await _controller.removeStaticDhcpLease(lease);
                  if (message != null && mounted) _showMessage(message);
                },
              ),
              RouterWifiScreen(
                radios: state.wirelessRadios,
                busy: state.busy,
                onToggle: (radio) =>
                    _setWirelessEnabled(radio, !radio.enabled),
                onEditSsid: _editWirelessSecurity,
                onEditRadio: _editWirelessRadio,
              ),
              RouterSystemScreen(
                overview: overview,
                connectedName: state.connectedName ?? '',
                onOpenThemeSettings: _openThemeSettings,
                onSwitchRouter: _showRouterPicker,
                onReboot: _confirmReboot,
                onDisconnect: _disconnect,
              ),
              RouterManagementScreen(state: state),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildRouterPickerPage(RouterState state) {
    final colors = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 32),
      children: [
        Text(
          'Your network, clearly.',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 7),
        Text(
          'Connect to an OpenWrt router to monitor devices, manage Wi-Fi and inspect system status.',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: colors.onSurfaceVariant,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 22),
        WrtCard(
          padding: const EdgeInsets.all(22),
          child: Column(
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Icon(
                  Icons.router_outlined,
                  color: colors.primary,
                  size: 34,
                ),
              ),
              const SizedBox(height: 15),
              Text(
                state.profiles.isEmpty
                    ? 'Connect your first router'
                    : 'Choose a router',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 7),
              Text(
                'Router addresses and credentials are stored securely on this device.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _addRouter,
                  icon: const Icon(Icons.add),
                  label: const Text('Add router'),
                ),
              ),
            ],
          ),
        ),
        if (state.profiles.isNotEmpty) ...[
          const SizedBox(height: 24),
          const WrtSectionHeader(title: 'Saved routers'),
          for (final profile in state.profiles)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: WrtCard(
                padding: EdgeInsets.zero,
                child: ListTile(
                  leading: const CircleAvatar(
                    child: Icon(Icons.router_outlined),
                  ),
                  title: Text(profile.name),
                  subtitle: WrtMonoText(profile.url),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: state.busy ? null : () => _connect(profile),
                ),
              ),
            ),
        ],
        if (state.busy) ...[
          const SizedBox(height: 18),
          const Center(child: CircularProgressIndicator()),
          const Center(child: Text('Connecting to router…')),
        ],
        if (state.error != null) ...[
          const SizedBox(height: 16),
          _errorBanner(state.error!),
        ],
      ],
    );
  }

  Widget _errorBanner(String message) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 4),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: colors.errorContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline, color: colors.onErrorContainer),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: colors.onErrorContainer),
            ),
          ),
        ],
      ),
    );
  }
}
