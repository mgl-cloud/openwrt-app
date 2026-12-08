import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/ubus_client.dart';
import '../../authentication/data/ubus_auth_data_source.dart';
import '../../wireless/data/wireless_data_source.dart';
import '../data/router_overview_data_source.dart';
import '../data/device_management_data_source.dart';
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

  RouterProfileRepository get _repository =>
      ref.read(routerProfileRepositoryProvider);

  @override
  RouterState build() {
    ref.onDispose(() {
      unawaited(_releaseActiveSession());
    });
    Future<void>.microtask(loadProfiles);
    return const RouterState();
  }

  Future<void> _releaseActiveSession() async {
    final client = _activeClient;
    final sessionId = _activeSessionId;
    _activeClient = null;
    _activeSessionId = null;
    if (client == null) return;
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
      if (!ref.mounted) return;
      state = state.copyWith(profiles: profiles, loading: false);
    } catch (error) {
      if (!ref.mounted) return;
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
      state = state.copyWith(
        connectedName: profile.name,
        overview: overview,
        wirelessRadios: wireless,
        staticDhcpLeases: staticLeases,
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
      if (!ref.mounted) return;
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
    if (client == null || sessionId == null || state.busy) return;
    state = state.copyWith(busy: true, clearError: true);
    try {
      final overview = await RouterOverviewDataSource(client).load(sessionId);
      final wireless = await _readWireless(client, sessionId);
      final staticLeases = await _readStaticLeases(client, sessionId);
      if (!ref.mounted) return;
      state = state.copyWith(
        overview: overview,
        wirelessRadios: wireless,
        staticDhcpLeases: staticLeases,
        busy: false,
        clearError: true,
      );
    } catch (error) {
      if (!ref.mounted) return;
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
      if (!ref.mounted) return null;

      state = state.copyWith(
        overview: overview,
        busy: false,
        clearError: true,
      );
      return 'DHCP lease renewed for ${networkInterface.name}';
    } catch (error) {
      if (!ref.mounted) return null;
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
    if (client == null || sessionId == null || state.busy) return null;
    state = state.copyWith(busy: true, clearError: true);
    try {
      await RouterOverviewDataSource(client).setInterfaceEnabled(
        sessionId: sessionId,
        interfaceName: networkInterface.name,
        enabled: enabled,
      );
      if (!ref.mounted) return null;
      state = state.copyWith(busy: false);
      return 'Interface ${networkInterface.name} ${enabled ? "enabled" : "disabled"}';
    } catch (error) {
      if (!ref.mounted) return null;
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
    if (client == null || sessionId == null || state.busy) return null;
    state = state.copyWith(busy: true, clearError: true);
    try {
      await WirelessDataSource(client).setEnabled(
        sessionId: sessionId,
        device: radio.device,
        enabled: enabled,
      );
      await Future<void>.delayed(const Duration(seconds: 2));
      final radios = await WirelessDataSource(client).load(sessionId);
      if (!ref.mounted) return null;
      state = state.copyWith(wirelessRadios: radios, busy: false);
      return enabled ? 'Wi-Fi radio enabled' : 'Wi-Fi radio disabled';
    } catch (error) {
      if (!ref.mounted) return null;
      state = state.copyWith(
        busy: false,
        error: 'Could not change Wi-Fi state: $error',
      );
      return null;
    }
  }

  Future<String?> setWirelessSsid(
    WirelessInterface wirelessInterface,
    String ssid,
  ) async {
    final client = _activeClient;
    final sessionId = _activeSessionId;
    if (client == null || sessionId == null || state.busy) return null;
    state = state.copyWith(busy: true, clearError: true);
    try {
      await WirelessDataSource(client).setSsid(
        sessionId: sessionId,
        section: wirelessInterface.section,
        ssid: ssid,
      );
      await Future<void>.delayed(const Duration(seconds: 2));
      final radios = await WirelessDataSource(client).load(sessionId);
      if (!ref.mounted) return null;
      state = state.copyWith(wirelessRadios: radios, busy: false);
      return 'Wi-Fi network name updated';
    } catch (error) {
      if (!ref.mounted) return null;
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
    if (client == null || sessionId == null || state.busy) return null;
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
      if (!ref.mounted) return null;
      state = state.copyWith(wirelessRadios: radios, busy: false);
      return 'Wi-Fi security settings updated';
    } catch (error) {
      if (!ref.mounted) return null;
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
    if (client == null || sessionId == null || state.busy) return null;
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
      if (!ref.mounted) return null;
      state = state.copyWith(wirelessRadios: radios, busy: false);
      return 'Wi-Fi settings updated';
    } catch (error) {
      if (!ref.mounted) return null;
      state = state.copyWith(
        busy: false,
        error: 'Could not update Wi-Fi settings: $error',
      );
      return null;
    }
  }

  Future<void> disconnect() async {
    await _releaseActiveSession();
    if (!ref.mounted) return;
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
    if (client == null || sessionId == null || state.busy) return null;
    state = state.copyWith(busy: true, clearError: true);
    try {
      await client.call(
        sessionId: sessionId,
        object: 'system',
        method: 'reboot',
      );
      if (!ref.mounted) return null;
      state = state.copyWith(busy: false);
      return 'Reboot command sent. The router will disconnect while restarting.';
    } catch (error) {
      if (!ref.mounted) return null;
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
    if (client == null || sessionId == null || state.busy) return null;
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
      if (!ref.mounted) return null;
      state = state.copyWith(staticDhcpLeases: leases, busy: false);
      return existing == null ? 'Static DHCP reservation added' : 'Reservation updated';
    } catch (error) {
      if (!ref.mounted) return null;
      state = state.copyWith(busy: false, error: 'Could not save reservation: $error');
      return null;
    }
  }

  Future<String?> removeStaticDhcpLease(StaticDhcpLease lease) async {
    final client = _activeClient;
    final sessionId = _activeSessionId;
    if (client == null || sessionId == null || state.busy) return null;
    state = state.copyWith(busy: true, clearError: true);
    try {
      final source = DeviceManagementDataSource(client);
      await source.remove(sessionId: sessionId, lease: lease);
      final leases = await source.load(sessionId);
      if (!ref.mounted) return null;
      state = state.copyWith(staticDhcpLeases: leases, busy: false);
      return 'Static DHCP reservation removed';
    } catch (error) {
      if (!ref.mounted) return null;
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

  void selectTab(int index) {
    state = state.copyWith(selectedTab: index);
  }
}
