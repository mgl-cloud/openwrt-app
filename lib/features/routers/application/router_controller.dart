import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/ubus_client.dart';
import '../../authentication/data/ubus_auth_data_source.dart';
import '../../wireless/data/wireless_data_source.dart';
import '../data/router_overview_data_source.dart';
import '../data/device_management_data_source.dart';
import '../data/router_management_data_source.dart';
import '../data/router_system_transfer_data_source.dart';
import '../data/router_profile_repository.dart';
import '../domain/router_profile.dart';

final routerProfileRepositoryProvider = Provider<RouterProfileRepository>(
  (ref) => RouterProfileRepository(),
);

final routerControllerProvider =
    NotifierProvider<RouterController, RouterState>(RouterController.new);

class RouterState {
  const RouterState({
    this.profiles = const [],
    this.connectedName,
    this.overview,
    this.wirelessRadios = const [],
    this.staticDhcpLeases = const [],
    this.firewallRules = const [],
    this.firewallRedirects = const [],
    this.networkSections = const [],
    this.dhcpSections = const [],
    this.systemSections = const [],
    this.wireguardSections = const [],
    this.sqmSections = const [],
    this.traffic = const [],
    this.trafficRates = const {},
    this.trafficHistory = const {},
    this.loading = true,
    this.busy = false,
    this.error,
    this.selectedTab = 0,
  });

  final List<RouterProfile> profiles;
  final String? connectedName;
  final RouterOverview? overview;
  final List<WirelessRadio> wirelessRadios;
  final List<StaticDhcpLease> staticDhcpLeases;
  final List<UciSection> firewallRules;
  final List<UciSection> firewallRedirects;
  final List<UciSection> networkSections;
  final List<UciSection> dhcpSections;
  final List<UciSection> systemSections;
  final List<UciSection> wireguardSections;
  final List<UciSection> sqmSections;
  final List<InterfaceTraffic> traffic;
  final Map<String, TrafficHistoryPoint> trafficRates;
  final Map<String, List<TrafficHistoryPoint>> trafficHistory;
  final bool loading;
  final bool busy;
  final String? error;
  final int selectedTab;

  bool get isConnected => overview != null;

  RouterState copyWith({
    List<RouterProfile>? profiles,
    String? connectedName,
    RouterOverview? overview,
    List<WirelessRadio>? wirelessRadios,
    List<StaticDhcpLease>? staticDhcpLeases,
    List<UciSection>? firewallRules,
    List<UciSection>? firewallRedirects,
    List<UciSection>? networkSections,
    List<UciSection>? dhcpSections,
    List<UciSection>? systemSections,
    List<UciSection>? wireguardSections,
    List<UciSection>? sqmSections,
    List<InterfaceTraffic>? traffic,
    Map<String, TrafficHistoryPoint>? trafficRates,
    Map<String, List<TrafficHistoryPoint>>? trafficHistory,
    bool? loading,
    bool? busy,
    String? error,
    bool clearError = false,
    bool clearOverview = false,
    bool clearConnectedName = false,
    int? selectedTab,
  }) {
    return RouterState(
      profiles: profiles ?? this.profiles,
      connectedName: clearConnectedName
          ? null
          : connectedName ?? this.connectedName,
      overview: clearOverview ? null : overview ?? this.overview,
      wirelessRadios: wirelessRadios ?? this.wirelessRadios,
      staticDhcpLeases: staticDhcpLeases ?? this.staticDhcpLeases,
      firewallRules: firewallRules ?? this.firewallRules,
      firewallRedirects: firewallRedirects ?? this.firewallRedirects,
      networkSections: networkSections ?? this.networkSections,
      dhcpSections: dhcpSections ?? this.dhcpSections,
      systemSections: systemSections ?? this.systemSections,
      wireguardSections: wireguardSections ?? this.wireguardSections,
      sqmSections: sqmSections ?? this.sqmSections,
      traffic: traffic ?? this.traffic,
      trafficRates: trafficRates ?? this.trafficRates,
      trafficHistory: trafficHistory ?? this.trafficHistory,
      loading: loading ?? this.loading,
      busy: busy ?? this.busy,
      error: clearError ? null : error ?? this.error,
      selectedTab: selectedTab ?? this.selectedTab,
    );
  }
}

/// Coordinates router sessions and feature data sources independently of UI.
class RouterController extends Notifier<RouterState> {
  UbusClient? _activeClient;
  String? _activeSessionId;
  Timer? _trafficTimer;
  bool _trafficRefreshing = false;

  RouterProfileRepository get _repository =>
      ref.read(routerProfileRepositoryProvider);

  @override
  RouterState build() {
    ref.onDispose(() {
      _trafficTimer?.cancel();
      unawaited(_releaseActiveSession());
    });
    Future<void>.microtask(loadProfiles);
    return const RouterState();
  }

  Future<void> _releaseActiveSession() async {
    _trafficTimer?.cancel();
    _trafficTimer = null;
    final client = _activeClient;
    final sessionId = _activeSessionId;
    _activeClient = null;
    _activeSessionId = null;
    if (client == null) {
      return;
    }
    if (sessionId != null) {
      try {
        await UbusAuthDataSource(client).logout(sessionId);
      } catch (_) {
        // The router may already have expired or invalidated this session.
      }
    }
    await client.close();
  }

  Future<void> loadProfiles() async {
    try {
      final profiles = await _repository.loadAll();
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(profiles: profiles, loading: false);
    } catch (error) {
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(
        loading: false,
        error: 'Unable to read saved routers: $error',
      );
    }
  }

  Future<void> saveProfile(RouterProfile profile) async {
    await _repository.save(profile);
    await loadProfiles();
  }

  Future<void> deleteProfile(String id) async {
    await _repository.delete(id);
    await loadProfiles();
  }

  Future<void> connect(RouterProfile profile) async {
    await _releaseActiveSession();
    UbusClient? connectingClient;
    String? connectingSessionId;
    state = state.copyWith(
      busy: true,
      clearError: true,
      clearOverview: true,
      clearConnectedName: true,
      wirelessRadios: const [],
      staticDhcpLeases: const [],
      dhcpSections: const [],
      traffic: const [],
      trafficRates: const {},
      trafficHistory: const {},
    );
    try {
      final client = UbusClient(routerUrl: profile.url);
      connectingClient = client;
      final session = await UbusAuthDataSource(client).login(
        username: profile.username,
        password: profile.password,
      );
      connectingSessionId = session.id;
      final overview = await RouterOverviewDataSource(client).load(session.id);
      final wireless = await _readWireless(client, session.id);
      final staticLeases = await _readStaticLeases(client, session.id);
      final management = await _readManagement(client, session.id);
      if (!ref.mounted) {
        try {
          await UbusAuthDataSource(client).logout(session.id);
        } catch (_) {
          // Best-effort cleanup if the controller was disposed mid-connect.
        }
        await client.close();
        return;
      }
      _activeClient = client;
      _activeSessionId = session.id;
      _startTrafficPolling();
      state = state.copyWith(
        connectedName: profile.name,
        overview: overview,
        wirelessRadios: wireless,
        staticDhcpLeases: staticLeases,
        firewallRules: management.rules,
        firewallRedirects: management.redirects,
        networkSections: management.network,
        dhcpSections: management.dhcp,
        systemSections: management.system,
        wireguardSections: management.wireguard,
        sqmSections: management.sqm,
        traffic: management.traffic,
        selectedTab: 0,
        busy: false,
        clearError: true,
      );
    } catch (error) {
      if (connectingClient != null) {
        if (connectingSessionId != null) {
          try {
            await UbusAuthDataSource(connectingClient)
                .logout(connectingSessionId);
          } catch (_) {
            // The login may have failed before a valid session was issued.
          }
        }
        await connectingClient.close();
      }
      if (!ref.mounted) {
        return;
      }
      _activeClient = null;
      _activeSessionId = null;
      state = state.copyWith(
        busy: false,
        error: 'Connection failed: $error',
      );
    }
  }

  Future<void> refresh() async {
    final client = _activeClient;
    final sessionId = _activeSessionId;
    if (client == null || sessionId == null || state.busy) {
      return;
    }
    state = state.copyWith(busy: true, clearError: true);
    try {
      final overview = await RouterOverviewDataSource(client).load(sessionId);
      final wireless = await _readWireless(client, sessionId);
      final staticLeases = await _readStaticLeases(client, sessionId);
      final management = await _readManagement(client, sessionId);
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(
        overview: overview,
        wirelessRadios: wireless,
        staticDhcpLeases: staticLeases,
        firewallRules: management.rules,
        firewallRedirects: management.redirects,
        networkSections: management.network,
        dhcpSections: management.dhcp,
        systemSections: management.system,
        wireguardSections: management.wireguard,
        sqmSections: management.sqm,
        traffic: management.traffic,
        busy: false,
        clearError: true,
      );
    } catch (error) {
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(
        busy: false,
        error: 'Refresh failed: $error',
      );
    }
  }

  Future<String?> renewDhcpLease(RouterInterface networkInterface) async {
    final client = _activeClient;
    final sessionId = _activeSessionId;
    if (client == null ||
        sessionId == null ||
        state.busy ||
        !networkInterface.supportsDhcpRenew) {
      return null;
    }

    state = state.copyWith(busy: true, clearError: true);
    try {
      await RouterOverviewDataSource(client).renewDhcp(
        sessionId: sessionId,
        interfaceName: networkInterface.name,
      );
      await Future<void>.delayed(const Duration(seconds: 2));
      final overview = await RouterOverviewDataSource(client).load(sessionId);
      if (!ref.mounted) {
        return null;
      }

      state = state.copyWith(
        overview: overview,
        busy: false,
        clearError: true,
      );
      return 'DHCP lease renewed for ${networkInterface.name}';
    } catch (error) {
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(
        busy: false,
        error: 'Could not renew DHCP lease: $error',
      );
      return null;
    }
  }

  Future<String?> setInterfaceEnabled(
    RouterInterface networkInterface,
    bool enabled,
  ) async {
    final client = _activeClient;
    final sessionId = _activeSessionId;
    if (client == null || sessionId == null || state.busy) {
      return null;
    }
    state = state.copyWith(busy: true, clearError: true);
    try {
      await RouterOverviewDataSource(client).setInterfaceEnabled(
        sessionId: sessionId,
        interfaceName: networkInterface.name,
        enabled: enabled,
      );
      await Future<void>.delayed(const Duration(seconds: 1));
      final overview = await RouterOverviewDataSource(client).load(sessionId);
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(overview: overview, busy: false);
      return 'Interface ${networkInterface.name} ${enabled ? "enabled" : "disabled"}';
    } catch (error) {
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(
        busy: false,
        error: 'Could not change interface state: $error',
      );
      return null;
    }
  }

  Future<String?> setWirelessEnabled(
    WirelessRadio radio,
    bool enabled,
  ) async {
    final client = _activeClient;
    final sessionId = _activeSessionId;
    if (client == null || sessionId == null || state.busy) {
      return null;
    }
    state = state.copyWith(busy: true, clearError: true);
    try {
      await WirelessDataSource(client).setEnabled(
        sessionId: sessionId,
        device: radio.device,
        enabled: enabled,
      );
      await Future<void>.delayed(const Duration(seconds: 2));
      final radios = await WirelessDataSource(client).load(sessionId);
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(wirelessRadios: radios, busy: false);
      return enabled ? 'Wi-Fi radio enabled' : 'Wi-Fi radio disabled';
    } catch (error) {
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(
        busy: false,
        error: 'Could not change Wi-Fi state: $error',
      );
      return null;
    }
  }

  Future<String?> updateWirelessRadioSettings(
    WirelessRadio radio, {
    required String channel,
    required String bandwidth,
    String? country,
    String? band,
  }) async {
    final client = _activeClient;
    final sessionId = _activeSessionId;
    if (client == null || sessionId == null || state.busy) {
      return null;
    }
    state = state.copyWith(busy: true, clearError: true);
    try {
      await WirelessDataSource(client).setRadioSettings(
        sessionId: sessionId,
        device: radio.device,
        channel: channel,
        bandwidth: bandwidth,
        country: country,
        band: band,
      );
      await Future<void>.delayed(const Duration(seconds: 2));
      final radios = await WirelessDataSource(client).load(sessionId);
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(wirelessRadios: radios, busy: false);
      return 'Radio settings updated';
    } catch (error) {
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(busy: false, error: 'Could not update radio settings: $error');
      return null;
    }
  }

  Future<String?> setWirelessSsid(
    WirelessInterface wirelessInterface,
    String ssid,
  ) async {
    final client = _activeClient;
    final sessionId = _activeSessionId;
    if (client == null || sessionId == null || state.busy) {
      return null;
    }
    state = state.copyWith(busy: true, clearError: true);
    try {
      await WirelessDataSource(client).setSsid(
        sessionId: sessionId,
        section: wirelessInterface.section,
        ssid: ssid,
      );
      await Future<void>.delayed(const Duration(seconds: 2));
      final radios = await WirelessDataSource(client).load(sessionId);
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(wirelessRadios: radios, busy: false);
      return 'Wi-Fi network name updated';
    } catch (error) {
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(
        busy: false,
        error: 'Could not update Wi-Fi network name: $error',
      );
      return null;
    }
  }

  Future<String?> setWirelessSecurity(
    WirelessInterface wirelessInterface, {
    required String encryption,
    required String password,
  }) async {
    final client = _activeClient;
    final sessionId = _activeSessionId;
    if (client == null || sessionId == null || state.busy) {
      return null;
    }
    state = state.copyWith(busy: true, clearError: true);
    try {
      await WirelessDataSource(client).setSecurity(
        sessionId: sessionId,
        section: wirelessInterface.section,
        encryption: encryption,
        password: password,
      );
      await Future<void>.delayed(const Duration(seconds: 2));
      final radios = await WirelessDataSource(client).load(sessionId);
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(wirelessRadios: radios, busy: false);
      return 'Wi-Fi security settings updated';
    } catch (error) {
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(
        busy: false,
        error: 'Could not update Wi-Fi security: $error',
      );
      return null;
    }
  }

  Future<String?> updateWirelessSettings(
    WirelessInterface wirelessInterface, {
    required String ssid,
    required String encryption,
    required String password,
  }) async {
    final client = _activeClient;
    final sessionId = _activeSessionId;
    if (client == null || sessionId == null || state.busy) {
      return null;
    }
    state = state.copyWith(busy: true, clearError: true);
    try {
      await WirelessDataSource(client).setSettings(
        sessionId: sessionId,
        section: wirelessInterface.section,
        ssid: ssid,
        encryption: encryption,
        password: password,
      );
      await Future<void>.delayed(const Duration(seconds: 2));
      final radios = await WirelessDataSource(client).load(sessionId);
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(wirelessRadios: radios, busy: false);
      return 'Wi-Fi settings updated';
    } catch (error) {
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(
        busy: false,
        error: 'Could not update Wi-Fi settings: $error',
      );
      return null;
    }
  }

  Future<void> disconnect() async {
    await _releaseActiveSession();
    if (!ref.mounted) {
        return;
      }
    state = state.copyWith(
      clearOverview: true,
      clearConnectedName: true,
      wirelessRadios: const [],
      staticDhcpLeases: const [],
      busy: false,
      clearError: true,
      selectedTab: 0,
    );
  }

  Future<String?> rebootRouter() async {
    final client = _activeClient;
    final sessionId = _activeSessionId;
    if (client == null || sessionId == null || state.busy) {
      return null;
    }
    state = state.copyWith(busy: true, clearError: true);
    try {
      await client.call(
        sessionId: sessionId,
        object: 'system',
        method: 'reboot',
      );
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(busy: false);
      return 'Reboot command sent. The router will disconnect while restarting.';
    } catch (error) {
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(
        busy: false,
        error: 'Could not reboot router: $error',
      );
      return null;
    }
  }

  Future<List<StaticDhcpLease>> _readStaticLeases(
    UbusClient client,
    String sessionId,
  ) async {
    try {
      return await DeviceManagementDataSource(client).load(sessionId);
    } catch (_) {
      return const [];
    }
  }

  Future<String?> saveStaticDhcpLease({
    StaticDhcpLease? existing,
    required String name,
    required String macAddress,
    required String ipAddress,
  }) async {
    final client = _activeClient;
    final sessionId = _activeSessionId;
    if (client == null || sessionId == null || state.busy) {
      return null;
    }
    state = state.copyWith(busy: true, clearError: true);
    try {
      final source = DeviceManagementDataSource(client);
      if (existing == null) {
        await source.add(
          sessionId: sessionId,
          name: name,
          macAddress: macAddress,
          ipAddress: ipAddress,
        );
      } else {
        await source.update(
          sessionId: sessionId,
          lease: existing,
          name: name,
          macAddress: macAddress,
          ipAddress: ipAddress,
        );
      }
      final leases = await source.load(sessionId);
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(staticDhcpLeases: leases, busy: false);
      return existing == null ? 'Static DHCP reservation added' : 'Reservation updated';
    } catch (error) {
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(busy: false, error: 'Could not save reservation: $error');
      return null;
    }
  }

  Future<String?> removeStaticDhcpLease(StaticDhcpLease lease) async {
    final client = _activeClient;
    final sessionId = _activeSessionId;
    if (client == null || sessionId == null || state.busy) {
      return null;
    }
    state = state.copyWith(busy: true, clearError: true);
    try {
      final source = DeviceManagementDataSource(client);
      await source.remove(sessionId: sessionId, lease: lease);
      final leases = await source.load(sessionId);
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(staticDhcpLeases: leases, busy: false);
      return 'Static DHCP reservation removed';
    } catch (error) {
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(busy: false, error: 'Could not remove reservation: $error');
      return null;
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


  Future<({List<UciSection> rules, List<UciSection> redirects,
    List<UciSection> network, List<UciSection> dhcp, List<UciSection> system,
    List<UciSection> wireguard, List<UciSection> sqm,
    List<InterfaceTraffic> traffic})> _readManagement(
    UbusClient client, String sessionId,
  ) async {
    final source = RouterManagementDataSource(client);
    Future<List<UciSection>> optional(String config, Set<String>? types) async {
      try { return await source.loadSections(sessionId, config, types: types); }
      catch (_) { return const []; }
    }
    List<InterfaceTraffic> traffic;
    try { traffic = await source.loadTraffic(sessionId); }
    catch (_) { traffic = const []; }
    final values = await Future.wait([
      optional('firewall', {'rule'}),
      optional('firewall', {'redirect'}),
      optional('network', {'interface'}),
      optional('system', {'system', 'timeserver'}),
      optional('network', null),
      optional('sqm', null),
      optional('dhcp', {'dhcp'}),
    ]);
    return (rules: values[0], redirects: values[1], network: values[2],
      system: values[3], wireguard: values[4].where((section) => section.options['proto'] == 'wireguard' || section.type.startsWith('wireguard_')).toList(), sqm: values[5], dhcp: values[6], traffic: traffic);
  }

  Future<String?> saveFirewallEntry({
    UciSection? existing, required String type,
    required Map<String, dynamic> values,
  }) async {
    final client = _activeClient; final sessionId = _activeSessionId;
    if (client == null || sessionId == null || state.busy) {
      return null;
    }
    state = state.copyWith(busy: true, clearError: true);
    try {
      final source = RouterManagementDataSource(client);
      if (existing == null) {
        await source.addSection(sessionId: sessionId, config: 'firewall',
          type: type, values: values, reloadFirewall: true);
      } else {
        await source.saveSection(sessionId: sessionId, config: 'firewall',
          section: existing.name, values: values, reloadFirewall: true);
      }
      final data = await _readManagement(client, sessionId);
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(firewallRules: data.rules,
        firewallRedirects: data.redirects, busy: false);
      return existing == null ? 'Firewall entry added' : 'Firewall entry updated';
    } catch (error) {
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(busy: false, error: 'Firewall update failed: $error');
      return null;
    }
  }

  Future<String?> removeFirewallEntry(UciSection entry) async {
    final client = _activeClient; final sessionId = _activeSessionId;
    if (client == null || sessionId == null || state.busy) {
      return null;
    }
    state = state.copyWith(busy: true, clearError: true);
    try {
      await RouterManagementDataSource(client).removeSection(
        sessionId: sessionId, config: 'firewall', section: entry.name,
        reloadFirewall: true);
      final data = await _readManagement(client, sessionId);
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(firewallRules: data.rules,
        firewallRedirects: data.redirects, busy: false);
      return 'Firewall entry removed';
    } catch (error) {
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(busy: false, error: 'Firewall removal failed: $error');
      return null;
    }
  }

  Future<String?> saveNetworkInterface({
    required String section, required String protocol,
    String? ipAddress, String? netmask, String? gateway,
    String? pppoeUsername, String? pppoePassword,
    List<String> dns = const [],
  }) async {
    final client = _activeClient; final sessionId = _activeSessionId;
    if (client == null || sessionId == null || state.busy) {
      return null;
    }
    state = state.copyWith(busy: true, clearError: true);
    try {
      await RouterManagementDataSource(client).updateNetworkInterface(
        sessionId: sessionId, section: section, protocol: protocol,
        ipAddress: ipAddress, netmask: netmask, gateway: gateway,
        pppoeUsername: pppoeUsername, pppoePassword: pppoePassword, dns: dns);
      await Future<void>.delayed(const Duration(seconds: 2));
      final overview = await RouterOverviewDataSource(client).load(sessionId);
      final data = await _readManagement(client, sessionId);
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(overview: overview,
        networkSections: data.network, traffic: data.traffic, busy: false);
      return 'Network settings saved. Reconnect if the interface address changed.';
    } catch (error) {
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(busy: false, error: 'Network update failed: $error');
      return null;
    }
  }

  Future<String?> saveDhcpServer({
    required UciSection section,
    required String start,
    required String limit,
    required String leaseTime,
    required bool enabled,
  }) async {
    final client = _activeClient;
    final sessionId = _activeSessionId;
    if (client == null || sessionId == null || state.busy) return null;
    state = state.copyWith(busy: true, clearError: true);
    try {
      await RouterManagementDataSource(client).updateDhcpServer(
        sessionId: sessionId,
        section: section.name,
        start: start,
        limit: limit,
        leaseTime: leaseTime,
        enabled: enabled,
      );
      final sections = await RouterManagementDataSource(client)
          .loadSections(sessionId, 'dhcp', types: {'dhcp'});
      if (!ref.mounted) return null;
      state = state.copyWith(dhcpSections: sections, busy: false);
      return 'DHCP server settings saved';
    } catch (error) {
      if (!ref.mounted) return null;
      state = state.copyWith(busy: false, error: 'DHCP update failed: $error');
      return null;
    }
  }

  Future<String?> saveSystemSettings({
    required String section, required String hostname,
    required String timezone, required String zonename,
    required List<String> ntpServers,
  }) async {
    final client = _activeClient; final sessionId = _activeSessionId;
    if (client == null || sessionId == null || state.busy) {
      return null;
    }
    state = state.copyWith(busy: true, clearError: true);
    try {
      await RouterManagementDataSource(client).updateSystemSettings(
        sessionId: sessionId, section: section, hostname: hostname,
        timezone: timezone, zonename: zonename, ntpServers: ntpServers);
      final overview = await RouterOverviewDataSource(client).load(sessionId);
      final data = await _readManagement(client, sessionId);
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(overview: overview, systemSections: data.system,
        busy: false);
      return 'System settings saved';
    } catch (error) {
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(busy: false, error: 'System settings update failed: $error');
      return null;
    }
  }

  Future<String?> setSqmEnabled(UciSection section, bool enabled) async {
    final client = _activeClient;
    final sessionId = _activeSessionId;
    if (client == null || sessionId == null || state.busy) {
      return null;
    }
    state = state.copyWith(busy: true, clearError: true);
    try {
      await RouterManagementDataSource(client).saveSection(
        sessionId: sessionId,
        config: 'sqm',
        section: section.name,
        values: {'enabled': enabled ? '1' : '0'},
      );
      final data = await _readManagement(client, sessionId);
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(sqmSections: data.sqm, busy: false);
      return enabled ? 'SQM enabled' : 'SQM disabled';
    } catch (error) {
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(busy: false, error: 'Could not update SQM: $error');
      return null;
    }
  }

  void _startTrafficPolling() {
    _trafficTimer?.cancel();
    _trafficTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => unawaited(refreshTraffic()),
    );
  }

  Future<void> refreshTraffic() async {
    final client = _activeClient;
    final sessionId = _activeSessionId;
    if (client == null || sessionId == null || state.busy || _trafficRefreshing) {
      return;
    }
    _trafficRefreshing = true;
    try {
      final next = await RouterManagementDataSource(client).loadTraffic(sessionId);
      if (!ref.mounted) {
        return;
      }
      final previous = {for (final item in state.traffic) item.name: item};
      final rates = <String, TrafficHistoryPoint>{};
      final history = <String, List<TrafficHistoryPoint>>{
        for (final entry in state.trafficHistory.entries)
          entry.key: List<TrafficHistoryPoint>.from(entry.value),
      };
      for (final item in next) {
        final old = previous[item.name];
        if (old == null) {
          continue;
        }
        final seconds = item.sampledAt.difference(old.sampledAt).inMilliseconds / 1000;
        if (seconds <= 0) {
          continue;
        }
        final sample = TrafficHistoryPoint(
          sampledAt: item.sampledAt,
          rxBytesPerSecond: item.rxBytes >= old.rxBytes
              ? (item.rxBytes - old.rxBytes) / seconds
              : 0,
          txBytesPerSecond: item.txBytes >= old.txBytes
              ? (item.txBytes - old.txBytes) / seconds
              : 0,
        );
        rates[item.name] = sample;
        final points = history.putIfAbsent(item.name, () => []);
        points.add(sample);
        if (points.length > 60) {
          points.removeRange(0, points.length - 60);
        }
      }
      state = state.copyWith(
        traffic: next,
        trafficRates: rates,
        trafficHistory: history,
      );
    } catch (error) {
      if (ref.mounted) {
        state = state.copyWith(error: 'Traffic statistics unavailable: $error');
      }
    } finally {
      _trafficRefreshing = false;
    }
  }

  Future<Uint8List?> exportConfigurationBackup() async {
    final client = _activeClient;
    final sessionId = _activeSessionId;
    if (client == null || sessionId == null || state.busy) {
      return null;
    }
    state = state.copyWith(busy: true, clearError: true);
    try {
      final bytes = await RouterSystemTransferDataSource(client).createBackup(sessionId);
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(busy: false);
      return bytes;
    } catch (error) {
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(busy: false, error: 'Backup failed: $error');
      return null;
    }
  }

  Future<String?> validateConfigurationRestore(Stream<Uint8List> bytes) async {
    final client = _activeClient;
    final sessionId = _activeSessionId;
    if (client == null || sessionId == null || state.busy) {
      return null;
    }
    state = state.copyWith(busy: true, clearError: true);
    try {
      final listing = await RouterSystemTransferDataSource(client)
          .uploadAndValidateBackup(sessionId, bytes);
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(busy: false);
      return listing;
    } catch (error) {
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(busy: false, error: 'Backup validation failed: $error');
      return null;
    }
  }

  Future<String?> applyConfigurationRestore() async {
    final client = _activeClient;
    final sessionId = _activeSessionId;
    if (client == null || sessionId == null || state.busy) {
      return null;
    }
    state = state.copyWith(busy: true, clearError: true);
    try {
      await RouterSystemTransferDataSource(client).restoreBackup(sessionId);
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(busy: false);
      return 'Backup restored. Router is rebooting; reconnect after it starts.';
    } catch (error) {
      if (!ref.mounted) {
        return null;
      }
      final message = error.toString().contains('Unable to communicate with router')
          ? 'The router connection closed during restore/reboot. Keep it powered on and reconnect after it restarts.'
          : 'Restore failed: $error';
      state = state.copyWith(busy: false, error: message);
      return null;
    }
  }

  Future<String?> validateFirmwareImage(Stream<Uint8List> bytes) async {
    final client = _activeClient;
    final sessionId = _activeSessionId;
    if (client == null || sessionId == null || state.busy) {
      return null;
    }
    state = state.copyWith(busy: true, clearError: true);
    try {
      final message = await RouterSystemTransferDataSource(client)
          .uploadAndValidateFirmware(sessionId, bytes);
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(busy: false);
      return message;
    } catch (error) {
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(busy: false, error: 'Firmware validation failed: $error');
      return null;
    }
  }

  Future<String?> startFirmwareUpgrade({required bool keepSettings}) async {
    final client = _activeClient;
    final sessionId = _activeSessionId;
    if (client == null || sessionId == null || state.busy) {
      return null;
    }
    state = state.copyWith(busy: true, clearError: true);
    try {
      await RouterSystemTransferDataSource(client).startFirmwareUpgrade(
        sessionId, keepSettings: keepSettings);
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(busy: false);
      return 'Upgrade command submitted. Do not power off the router; wait several minutes before reconnecting.';
    } catch (error) {
      if (!ref.mounted) {
        return null;
      }
      final message = error.toString().contains('Unable to communicate with router')
          ? 'The router connection closed while starting sysupgrade. Keep it powered on and wait several minutes before reconnecting.'
          : 'Upgrade request returned an error: $error';
      state = state.copyWith(busy: false, error: message);
      return null;
    }
  }

  void selectTab(int index) {
    state = state.copyWith(selectedTab: index);
  }
}
