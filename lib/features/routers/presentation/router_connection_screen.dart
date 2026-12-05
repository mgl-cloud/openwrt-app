import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/ubus_client.dart';
import '../../authentication/data/ubus_auth_data_source.dart';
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
  Map<String, dynamic>? _board;
  Map<String, dynamic>? _system;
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
        _error = 'Unable to read saved routers: ' + error.toString();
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
      if (mounted) _showMessage('Could not save router: ' + error.toString());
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
      _board = null;
      _system = null;
    });
    try {
      final client = UbusClient(routerUrl: profile.url);
      final auth = UbusAuthDataSource(client);
      final session = await auth.login(
        username: profile.username,
        password: profile.password,
      );
      final results = await Future.wait([
        client.call(sessionId: session.id, object: 'system', method: 'board'),
        client.call(sessionId: session.id, object: 'system', method: 'info'),
      ]);
      if (!mounted) return;
      setState(() {
        _connectedName = profile.name;
        _board = results[0];
        _system = results[1];
        _busy = false;
      });
      _showMessage('Connected to ' + profile.name);
    } on DioException catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'Network error: ' + (error.message ?? error.type.name);
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'Connection failed: ' + error.toString();
      });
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

  String _value(Map<String, dynamic>? data, String key) {
    final value = data?[key];
    return value == null || value.toString().isEmpty ? '—' : value.toString();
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
                    if (_connectedName != null) ...[
                      const SizedBox(height: 20),
                      Text(
                        _connectedName!,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 12),
                      Card(
                        child: Column(
                          children: [
                            _infoTile('Model', _value(_board, 'model')),
                            _infoTile('Board', _value(_board, 'board_name')),
                            _infoTile('Kernel', _value(_board, 'kernel')),
                            _infoTile('Firmware', _value(_board, 'release')),
                            _infoTile('Hostname', _value(_system, 'hostname')),
                            _infoTile('Uptime', _value(_system, 'uptime')),
                            _infoTile('Local time', _value(_system, 'localtime')),
                          ],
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
