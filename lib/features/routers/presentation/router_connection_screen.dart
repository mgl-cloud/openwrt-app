import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design_system/wrt_components.dart';
import '../../settings/presentation/theme_settings_screen.dart';
import '../../wireless/data/wireless_data_source.dart';
import 'router_controller.dart';
import '../domain/router_profile.dart';
import 'screens/router_dashboard_screen.dart';
import 'screens/router_devices_screen.dart';
import 'screens/router_system_screen.dart';
import 'screens/router_wifi_screen.dart';

class RouterConnectionScreen extends ConsumerStatefulWidget {
  const RouterConnectionScreen({super.key});

  @override
  ConsumerState<RouterConnectionScreen> createState() =>
      _RouterConnectionScreenState();
}

class _RouterConnectionScreenState
    extends ConsumerState<RouterConnectionScreen> {
  final _nameController = TextEditingController();
  final _urlController = TextEditingController(text: 'http://192.168.1.1');
  final _usernameController = TextEditingController(text: 'root');
  final _passwordController = TextEditingController();

  RouterController get _controller =>
      ref.read(routerControllerProvider.notifier);

  @override
  void dispose() {
    _nameController.dispose();
    _urlController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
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
      await _controller.saveProfile(profile);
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
    await _controller.connect(profile);
    if (!mounted) return;
    final state = ref.read(routerControllerProvider);
    if (state.isConnected) _showMessage('Connected to ${profile.name}');
  }

  Future<void> _setWirelessEnabled(
    WirelessRadio radio,
    bool enabled,
  ) async {
    final message = await _controller.setWirelessEnabled(radio, enabled);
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
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Your routers',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              for (final profile in profiles)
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
                      if (sheetContext.mounted) Navigator.pop(sheetContext);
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
                busy: state.busy,
                onRefresh: _controller.refresh,
                onManageWifi: () => _controller.selectTab(2),
                onToggleRadio: (radio) =>
                    _setWirelessEnabled(radio, !radio.enabled),
              ),
              RouterDevicesScreen(overview: overview),
              RouterWifiScreen(
                radios: state.wirelessRadios,
                busy: state.busy,
                onToggle: (radio) =>
                    _setWirelessEnabled(radio, !radio.enabled),
              ),
              RouterSystemScreen(
                overview: overview,
                connectedName: state.connectedName ?? '',
                onOpenThemeSettings: _openThemeSettings,
                onSwitchRouter: _showRouterPicker,
              ),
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
