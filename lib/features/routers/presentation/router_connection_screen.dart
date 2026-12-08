import 'package:material_ui/material_ui.dart';

import '../../../core/network/ubus_client.dart';
import '../../authentication/data/ubus_auth_data_source.dart';
import '../data/router_profile_repository.dart';
import '../domain/router_profile.dart';
import '../data/router_overview_data_source.dart';
import '../../wireless/data/wireless_data_source.dart';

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
                  validator: (value) =>
                      value == null || value.trim().isEmpty ? 'Enter a name' : null,
                ),
                TextFormField(
                  controller: _urlController,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    labelText: 'Router URL',
                    hintText: 'http://192.168.1.1',
                  ),
                  validator: _validateUrl,
                ),
                TextFormField(
                  controller: _usernameController,
                  decoration: const InputDecoration(labelText: 'Username'),
                  validator: (value) => value == null || value.isEmpty
                      ? 'Enter a username'
                      : null,
                ),
                TextFormField(
                  controller: _passwordController,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Password'),
                  validator: (value) => value == null || value.isEmpty
                      ? 'Enter a password'
                      : null,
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
      final auth = UbusAuthDataSource(client);
      final session = await auth.login(
        username: profile.username,
        password: profile.password,
      );
      final overview = await RouterOverviewDataSource(client).load(session.id);
      final wireless = await _readWireless(client, session.id);
      if (!mounted) return;
      setState(() {
        _connectedName = profile.name;
        _overview = overview;
        _wirelessRadios = wireless;
        _activeClient = client;
        _activeSessionId = session.id;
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
    if (client == null || sessionId == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final overview = await RouterOverviewDataSource(client).load(sessionId);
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
      // Wireless support and RPC permissions vary by router firmware.
      return const [];
    }
  }

  Future<void> _setWirelessEnabled(WirelessRadio radio, bool enabled) async {
    final client = _activeClient;
    final sessionId = _activeSessionId;
    if (client == null || sessionId == null) return;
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

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.router_outlined),
            SizedBox(width: 10),
            Text('OpenWrt Manager'),
          ],
        ),
        actions: [
          if (_activeClient != null)
            IconButton(
              tooltip: 'Refresh router data',
              onPressed: _busy ? null : _refreshOverview,
              icon: const Icon(Icons.refresh),
            ),
          IconButton(
            tooltip: 'Add router',
            onPressed: _busy ? null : _addRouter,
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: _loadProfiles,
                child: ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    Text(
                      'Your routers',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Router addresses and credentials are stored in device secure storage.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                    ),
                    const SizedBox(height: 16),
                    if (_profiles.isEmpty)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            children: [
                              Icon(Icons.router, size: 44, color: colors.primary),
                              const SizedBox(height: 12),
                              const Text('No routers added yet'),
                              const SizedBox(height: 8),
                              const Text(
                                'Add your OpenWrt router to connect and read its system status.',
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 16),
                              FilledButton.icon(
                                onPressed: _addRouter,
                                icon: const Icon(Icons.add),
                                label: const Text('Add router'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    for (final profile in _profiles)
                      Card(
                        child: ListTile(
                          leading: const CircleAvatar(
                            child: Icon(Icons.router_outlined),
                          ),
                          title: Text(profile.name),
                          subtitle: Text(profile.url),
                          onTap: _busy ? null : () => _connect(profile),
                          trailing: PopupMenuButton<String>(
                            onSelected: (value) {
                              if (value == 'connect') _connect(profile);
                              if (value == 'delete') _remove(profile);
                            },
                            itemBuilder: (context) => const [
                              PopupMenuItem(
                                value: 'connect',
                                child: Text('Connect'),
                              ),
                              PopupMenuItem(
                                value: 'delete',
                                child: Text('Delete'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    if (_busy) ...[
                      const SizedBox(height: 16),
                      const Center(child: CircularProgressIndicator()),
                      const Center(child: Text('Connecting to router…')),
                    ],
                    if (_error != null) ...[
                      const SizedBox(height: 16),
                      Card(
                        color: colors.errorContainer,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            _error!,
                            style: TextStyle(color: colors.onErrorContainer),
                          ),
                        ),
                      ),
                    ],
                    if (_connectedName != null && _overview != null) ...[
                      const SizedBox(height: 20),
                      Text('Wi-Fi radios',
                          style: Theme.of(context).textTheme.titleLarge),
                      if (_wirelessRadios.isEmpty)
                        const Card(
                          child: ListTile(
                            leading: Icon(Icons.wifi_off),
                            title: Text('Wireless status unavailable'),
                            subtitle: Text(
                              'The router may not expose network.wireless status to this account.',
                            ),
                          ),
                        )
                      else
                        ..._wirelessRadios.map((radio) => Card(
                              child: Column(
                                children: [
                                  SwitchListTile(
                                    secondary: const Icon(Icons.wifi),
                                    title: Text(radio.device),
                                    subtitle: Text([
                                      if (radio.channel.isNotEmpty)
                                        'Channel ${radio.channel}',
                                      if (radio.bandwidth.isNotEmpty)
                                        radio.bandwidth,
                                      radio.up ? 'Radio active' : 'Radio inactive',
                                    ].join(' · ')),
                                    value: radio.enabled,
                                    onChanged: _busy
                                        ? null
                                        : (value) =>
                                            _setWirelessEnabled(radio, value),
                                  ),
                                  for (final iface in radio.interfaces)
                                    ListTile(
                                      dense: true,
                                      leading: Icon(
                                        iface.up
                                            ? Icons.wifi
                                            : Icons.wifi_off,
                                      ),
                                      title: Text(
                                        iface.ssid.isEmpty
                                            ? iface.name
                                            : iface.ssid,
                                      ),
                                      subtitle: Text([
                                        if (iface.mode.isNotEmpty) iface.mode,
                                        if (iface.encryption.isNotEmpty)
                                          iface.encryption,
                                        if (iface.network.isNotEmpty)
                                          iface.network,
                                      ].join(' · ')),
                                      trailing: Text(
                                        iface.up ? 'Up' : 'Down',
                                      ),
                                    ),
                                ],
                              ),
                            )),

                      Text(
                        _connectedName!,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 12),
                      Card(
                        child: Column(
                          children: [
                            _infoTile('Model', _overview!.model),
                            _infoTile('Board', _overview!.boardName),
                            _infoTile('Firmware', _overview!.firmware),
                            _infoTile('Kernel', _overview!.kernel),
                            _infoTile('Hostname', _overview!.hostname),
                            _infoTile('Uptime', _overview!.uptime?.toString() ?? '—'),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text('Network interfaces',
                          style: Theme.of(context).textTheme.titleLarge),
                      Card(
                        child: _overview!.interfaces.isEmpty
                            ? const ListTile(
                                title: Text('No interface data available'),
                                subtitle: Text('Check router RPC permissions.'),
                              )
                            : Column(
                                children: _overview!.interfaces.map((item) {
                                  return ListTile(
                                    leading: Icon(
                                      item.isUp ? Icons.check_circle : Icons.cancel,
                                      color: item.isUp ? colors.primary : colors.error,
                                    ),
                                    title: Text(item.name.isEmpty ? 'Interface' : item.name),
                                    subtitle: Text([
                                      if (item.device.isNotEmpty) item.device,
                                      if (item.ipv4Address.isNotEmpty) item.ipv4Address,
                                    ].join(' · ')),
                                    trailing: Text(item.isUp ? 'Up' : 'Down'),
                                  );
                                }).toList(),
                              ),
                      ),
                      const SizedBox(height: 16),
                      Text('DHCP clients',
                          style: Theme.of(context).textTheme.titleLarge),
                      Card(
                        child: _overview!.clients.isEmpty
                            ? const ListTile(
                                title: Text('No DHCP lease data available'),
                                subtitle: Text('No active leases or DHCP RPC access is unavailable.'),
                              )
                            : Column(
                                children: _overview!.clients.map((client) {
                                  return ListTile(
                                    leading: const Icon(Icons.devices_outlined),
                                    title: Text(client.hostname.isEmpty
                                        ? 'Unknown device'
                                        : client.hostname),
                                    subtitle: Text([
                                      client.ipAddress,
                                      client.macAddress,
                                    ].where((value) => value.isNotEmpty).join(' · ')),
                                  );
                                }).toList(),
                              ),
                      ),
                    ],
                  ],
                ),
              ),
      ),
    );
  }

  Widget _infoTile(String title, String value) => ListTile(
        dense: true,
        title: Text(title),
        subtitle: Text(value),
      );
}
