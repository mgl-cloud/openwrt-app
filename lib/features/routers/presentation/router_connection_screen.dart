import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/wrt_components.dart';
import '../../../core/network/ubus_client.dart';
import '../../../core/theme/theme_controller.dart';
import '../../authentication/data/ubus_auth_data_source.dart';
import '../../settings/presentation/theme_settings_screen.dart';
import '../../wireless/data/wireless_data_source.dart';
import '../data/router_overview_data_source.dart';
import '../data/router_profile_repository.dart';
import '../domain/router_profile.dart';

class RouterConnectionScreen extends StatefulWidget {
  const RouterConnectionScreen({super.key});

  @override
  State<RouterConnectionScreen> createState() => _RouterConnectionScreenState();
}

class _RouterConnectionScreenState extends State<RouterConnectionScreen> {
  final _repository = RouterProfileRepository();
  final _nameController = TextEditingController();
  final _urlController = TextEditingController(text: 'http://192.168.1.1');
  final _usernameController = TextEditingController(text: 'root');
  final _passwordController = TextEditingController();

  List<RouterProfile> _profiles = const [];
  String? _connectedName;
  RouterOverview? _overview;
  List<WirelessRadio> _wirelessRadios = const [];
  UbusClient? _activeClient;
  String? _activeSessionId;
  bool _loading = true;
  bool _busy = false;
  String? _error;
  int _selectedTab = 0;

  @override
  void initState() {
    super.initState();
    _loadProfiles();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _urlController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _loadProfiles() async {
    try {
      final profiles = await _repository.loadAll();
      if (!mounted) return;
      setState(() {
        _profiles = profiles;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Unable to read saved routers: $error';
      });
    }
  }

  Future<void> _addRouter() async {
    final formKey = GlobalKey<FormState>();
    _nameController.clear();
    _urlController.text = 'http://192.168.1.1';
    _usernameController.text = 'root';
    _passwordController.clear();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Add OpenWrt router'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(labelText: 'Router name'),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Enter a name'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _urlController,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    labelText: 'Router URL',
                    hintText: 'http://192.168.1.1',
                  ),
                  validator: _validateUrl,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _usernameController,
                  decoration: const InputDecoration(labelText: 'Username'),
                  validator: (value) =>
                      value == null || value.isEmpty ? 'Enter a username' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _passwordController,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Password'),
                  validator: (value) =>
                      value == null || value.isEmpty ? 'Enter a password' : null,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(dialogContext, true);
              }
            },
            child: const Text('Save router'),
          ),
        ],
      ),
    );

    if (saved != true || !mounted) return;
    final profile = RouterProfile(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: _nameController.text.trim(),
      url: _urlController.text.trim(),
      username: _usernameController.text.trim(),
      password: _passwordController.text,
    );
    try {
      await _repository.save(profile);
      await _loadProfiles();
      if (mounted) _showMessage('Router profile saved securely');
    } catch (error) {
      if (mounted) _showMessage('Could not save router: $error');
    }
  }

  String? _validateUrl(String? value) {
    if (value == null || value.trim().isEmpty) return 'Enter a router URL';
    final uri = Uri.tryParse(value.trim());
    if (uri == null ||
        !uri.hasAuthority ||
        uri.host.isEmpty ||
        !const ['http', 'https'].contains(uri.scheme) ||
        uri.userInfo.isNotEmpty) {
      return 'Use a valid http:// or https:// URL';
    }
    return null;
  }

  Future<void> _connect(RouterProfile profile) async {
    setState(() {
      _busy = true;
      _error = null;
      _overview = null;
    });
    try {
      final client = UbusClient(routerUrl: profile.url);
      final session = await UbusAuthDataSource(client).login(
        username: profile.username,
        password: profile.password,
      );
      final overview =
          await RouterOverviewDataSource(client).load(session.id);
      final wireless = await _readWireless(client, session.id);
      if (!mounted) return;
      setState(() {
        _connectedName = profile.name;
        _overview = overview;
        _wirelessRadios = wireless;
        _activeClient = client;
        _activeSessionId = session.id;
        _selectedTab = 0;
        _busy = false;
      });
      _showMessage('Connected to ${profile.name}');
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'Connection failed: $error';
      });
    }
  }

  Future<void> _refreshOverview() async {
    final client = _activeClient;
    final sessionId = _activeSessionId;
    if (client == null || sessionId == null || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final overview =
          await RouterOverviewDataSource(client).load(sessionId);
      final wireless = await _readWireless(client, sessionId);
      if (!mounted) return;
      setState(() {
        _overview = overview;
        _wirelessRadios = wireless;
        _busy = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'Refresh failed: $error';
      });
    }
  }

  Future<List<WirelessRadio>> _readWireless(
    UbusClient client,
    String sessionId,
  ) async {
    try {
      return await WirelessDataSource(client).load(sessionId);
    } catch (_) {
      return const [];
    }
  }

  Future<void> _setWirelessEnabled(
    WirelessRadio radio,
    bool enabled,
  ) async {
    final client = _activeClient;
    final sessionId = _activeSessionId;
    if (client == null || sessionId == null || _busy) return;
    setState(() => _busy = true);
    try {
      await WirelessDataSource(client).setEnabled(
        sessionId: sessionId,
        device: radio.device,
        enabled: enabled,
      );
      await Future<void>.delayed(const Duration(seconds: 2));
      final radios = await WirelessDataSource(client).load(sessionId);
      if (!mounted) return;
      setState(() {
        _wirelessRadios = radios;
        _busy = false;
      });
      _showMessage(enabled ? 'Wi-Fi radio enabled' : 'Wi-Fi radio disabled');
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      _showMessage('Could not change Wi-Fi state: $error');
    }
  }

  Future<void> _remove(RouterProfile profile) async {
    await _repository.delete(profile.id);
    await _loadProfiles();
  }

  Future<void> _showRouterPicker() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Your routers',
                style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 12),
              for (final profile in _profiles)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const CircleAvatar(
                    child: Icon(Icons.router_outlined),
                  ),
                  title: Text(profile.name),
                  subtitle: Text(profile.url),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _connect(profile);
                  },
                  trailing: IconButton(
                    tooltip: 'Remove router',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () async {
                      await _remove(profile);
                      if (sheetContext.mounted) {
                        Navigator.pop(sheetContext);
                      }
                    },
                  ),
                ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    _addRouter();
                  },
                  icon: const Icon(Icons.add),
                  label: const Text('Add router'),
                ),
              ),
            ],
          ),
        ),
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
    final connected = _activeClient != null && _overview != null;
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
                  Text(_connectedName ?? 'WrtPulse'),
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
              onPressed: _busy ? null : _refreshOverview,
              icon: const Icon(Icons.refresh),
            ),
          IconButton(
            tooltip: connected ? 'Switch router' : 'Add router',
            onPressed: connected ? _showRouterPicker : _addRouter,
            icon: Icon(connected ? Icons.swap_horiz : Icons.add),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : connected
              ? _buildConnectedPage()
              : _buildRouterPickerPage(),
      bottomNavigationBar: connected
          ? NavigationBar(
              selectedIndex: _selectedTab,
              onDestinationSelected: (index) =>
                  setState(() => _selectedTab = index),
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
              ],
            )
          : null,
    );
  }

  Widget _buildConnectedPage() {
    return Column(
      children: [
        if (_busy) const LinearProgressIndicator(minHeight: 2),
        if (_error != null) _errorBanner(_error!),
        Expanded(
          child: IndexedStack(
            index: _selectedTab,
            children: [
              _buildDashboard(),
              _buildDevicesPage(),
              _buildWifiPage(),
              _buildSystemPage(),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDashboard() {
    final overview = _overview!;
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
                  Text('Router overview',
                    style: Theme.of(context).textTheme.headlineMedium),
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
                  const Text('Router', style: TextStyle(
                    fontWeight: FontWeight.w700,
                  )),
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
                overview.model.isEmpty ? _connectedName! : overview.model,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 5),
              WrtMonoText(
                overview.firmware.isEmpty
                    ? 'OpenWrt'
                    : overview.firmware,
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Icon(Icons.schedule, size: 16,
                    color: colors.onSurfaceVariant),
                  const SizedBox(width: 7),
                  Text('Uptime  ${_formatUptime(overview.uptime)}',
                    style: Theme.of(context).textTheme.bodySmall),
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
              value: '${_wirelessRadios.length}',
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
            onPressed: () => setState(() => _selectedTab = 2),
            child: const Text('Manage'),
          ),
        ),
        if (_wirelessRadios.isEmpty)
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
          for (final radio in _wirelessRadios)
            _radioCard(radio, compact: true),
        const SizedBox(height: 22),
        WrtSectionHeader(
          title: 'Network interfaces',
          trailing: TextButton(
            onPressed: _refreshOverview,
            child: const Text('Refresh'),
          ),
        ),
        _interfaceCard(),
      ],
    );
  }

  Widget _buildDevicesPage() {
    final clients = _overview!.clients;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        Text('Connected devices',
          style: Theme.of(context).textTheme.headlineMedium),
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
                      horizontal: 16, vertical: 6,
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
                        WrtMonoText(clients[index].macAddress,
                          fontSize: 11),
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

  Widget _buildWifiPage() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        Text('Wi-Fi management',
          style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 5),
        Text(
          'Wireless radio status and controls from OpenWrt',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 18),
        if (_wirelessRadios.isEmpty)
          const WrtCard(
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.wifi_off),
              title: Text('No wireless radios found'),
              subtitle: Text(
                'Refresh the router or check wireless RPC permissions.',
              ),
            ),
          )
        else
          for (final radio in _wirelessRadios)
            _radioCard(radio),
      ],
    );
  }

  Widget _radioCard(WirelessRadio radio, {bool compact = false}) {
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
              title: Text(radio.device,
                style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text([
                if (radio.channel.isNotEmpty) 'Channel ${radio.channel}',
                if (radio.bandwidth.isNotEmpty) radio.bandwidth,
                radio.up ? 'Radio active' : 'Radio inactive',
              ].join(' · ')),
              value: radio.enabled,
              onChanged: _busy
                  ? null
                  : (value) => _setWirelessEnabled(radio, value),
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
                        color: iface.up ? colors.primary : colors.onSurfaceVariant,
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
                              Text([
                                if (iface.mode.isNotEmpty) iface.mode,
                                if (iface.encryption.isNotEmpty)
                                  iface.encryption,
                                if (iface.network.isNotEmpty) iface.network,
                              ].join(' · '),
                                style: Theme.of(context).textTheme.bodySmall),
                          ],
                        ),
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

  Widget _buildSystemPage() {
    final overview = _overview!;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        Text('System & settings',
          style: Theme.of(context).textTheme.headlineMedium),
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
              _systemInfoTile('Model', overview.model, Icons.router_outlined),
              const Divider(height: 1, indent: 56),
              _systemInfoTile('Board', overview.boardName,
                Icons.developer_board_outlined),
              const Divider(height: 1, indent: 56),
              _systemInfoTile('Firmware', overview.firmware,
                Icons.system_update_alt),
              const Divider(height: 1, indent: 56),
              _systemInfoTile('Kernel', overview.kernel,
                Icons.terminal),
              const Divider(height: 1, indent: 56),
              _systemInfoTile('Hostname', overview.hostname,
                Icons.computer_outlined),
              const Divider(height: 1, indent: 56),
              _systemInfoTile('Uptime', _formatUptime(overview.uptime),
                Icons.schedule),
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
            onTap: _openThemeSettings,
          ),
        ),
        const SizedBox(height: 20),
        const WrtSectionHeader(title: 'Session'),
        WrtCard(
          padding: EdgeInsets.zero,
          child: ListTile(
            leading: const Icon(Icons.swap_horiz),
            title: const Text('Switch router'),
            subtitle: Text(_connectedName ?? ''),
            trailing: const Icon(Icons.chevron_right),
            onTap: _showRouterPicker,
          ),
        ),
      ],
    );
  }

  Widget _systemInfoTile(String title, String value, IconData icon) {
    return ListTile(
      leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
      title: Text(title),
      subtitle: WrtMonoText(value.isEmpty ? '—' : value),
    );
  }

  Widget _interfaceCard() {
    final interfaces = _overview!.interfaces;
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
              subtitle: WrtMonoText([
                interfaces[index].device,
                interfaces[index].ipv4Address,
              ].where((value) => value.isNotEmpty).join(' · ')),
              trailing: Text(interfaces[index].isUp ? 'Up' : 'Down',
                style: Theme.of(context).textTheme.bodySmall),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildRouterPickerPage() {
    final colors = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 32),
      children: [
        Text('Your network, clearly.',
          style: Theme.of(context).textTheme.headlineMedium),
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
                child: Icon(Icons.router_outlined,
                  color: colors.primary, size: 34),
              ),
              const SizedBox(height: 15),
              Text(
                _profiles.isEmpty ? 'Connect your first router' : 'Choose a router',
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
        if (_profiles.isNotEmpty) ...[
          const SizedBox(height: 24),
          const WrtSectionHeader(title: 'Saved routers'),
          for (final profile in _profiles)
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
                  onTap: _busy ? null : () => _connect(profile),
                ),
              ),
            ),
        ],
        if (_busy) ...[
          const SizedBox(height: 18),
          const Center(child: CircularProgressIndicator()),
          const Center(child: Text('Connecting to router…')),
        ],
        if (_error != null) ...[
          const SizedBox(height: 16),
          _errorBanner(_error!),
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
            child: Text(message,
              style: TextStyle(color: colors.onErrorContainer)),
          ),
        ],
      ),
    );
  }

  String _formatUptime(int? seconds) {
    if (seconds == null || seconds < 0) return '—';
    final days = seconds ~/ 86400;
    final hours = (seconds % 86400) ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    if (days > 0) return '${days}d ${hours}h';
    if (hours > 0) return '${hours}h ${minutes}m';
    return '${minutes}m';
  }
}