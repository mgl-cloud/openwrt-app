import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/wrt_components.dart';
import '../../../core/network/ubus_client.dart';
import '../../authentication/data/ubus_auth_data_source.dart';
import '../../settings/presentation/theme_settings_screen.dart';
import '../../wireless/data/wireless_data_source.dart';
import '../data/router_overview_data_source.dart';
import '../data/router_profile_repository.dart';
import '../domain/router_profile.dart';
import 'screens/router_dashboard_screen.dart';
import 'screens/router_devices_screen.dart';
import 'screens/router_system_screen.dart';
import 'screens/router_wifi_screen.dart';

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
    final overview = _overview!;
    return Column(
      children: [
        if (_busy) const LinearProgressIndicator(minHeight: 2),
        if (_error != null) _errorBanner(_error!),
        Expanded(
          child: IndexedStack(
            index: _selectedTab,
            children: [
              RouterDashboardScreen(
                overview: overview,
                connectedName: _connectedName ?? 'OpenWrt',
                wirelessRadios: _wirelessRadios,
                busy: _busy,
                onRefresh: _refreshOverview,
                onManageWifi: () => setState(() => _selectedTab = 2),
                onToggleRadio: (radio) => _setWirelessEnabled(
                  radio,
                  !radio.enabled,
                ),
              ),
              RouterDevicesScreen(overview: overview),
              RouterWifiScreen(
                radios: _wirelessRadios,
                busy: _busy,
                onToggle: (radio) => _setWirelessEnabled(
                  radio,
                  !radio.enabled,
                ),
              ),
              RouterSystemScreen(
                overview: overview,
                connectedName: _connectedName ?? '',
                onOpenThemeSettings: _openThemeSettings,
                onSwitchRouter: _showRouterPicker,
              ),
            ],
          ),
        ),
      ],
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


}