import '../../../core/network/router_rpc_client.dart';

class WirelessRadio {
  const WirelessRadio({
    required this.device,
    required this.enabled,
    required this.up,
    required this.channel,
    required this.bandwidth,
    required this.country,
    required this.interfaces,
  });

  final String device;
  final bool enabled;
  final bool up;
  final String channel;
  final String bandwidth;
  final String country;
  final List<WirelessInterface> interfaces;
}

class WirelessInterface {
  const WirelessInterface({
    required this.name,
    required this.ssid,
    required this.mode,
    required this.encryption,
    required this.network,
    required this.up,
  });

  final String name;
  final String ssid;
  final String mode;
  final String encryption;
  final String network;
  final bool up;
}

/// Reads and controls radios through OpenWrt's network.wireless ubus object.
class WirelessDataSource {
  const WirelessDataSource(this._rpc);

  final RouterRpcClient _rpc;

  Future<List<WirelessRadio>> load(String sessionId) async {
    final payload = await _rpc.call(
      sessionId: sessionId,
      object: 'network.wireless',
      method: 'status',
    );
    final radios = <WirelessRadio>[];
    for (final entry in payload.entries) {
      final value = entry.value;
      if (value is! Map) continue;
      final config = value['config'] is Map ? value['config'] as Map : const {};
      final rawInterfaces = value['interfaces'];
      final interfaces = rawInterfaces is List
          ? rawInterfaces.whereType<Map>().map(_mapInterface).toList()
          : <WirelessInterface>[];
      radios.add(WirelessRadio(
        device: entry.key,
        enabled: value['disabled'] != true,
        up: value['up'] == true,
        channel: _string(config['channel']),
        bandwidth: _string(config['htmode']),
        country: _string(config['country']),
        interfaces: List.unmodifiable(interfaces),
      ));
    }
    return List.unmodifiable(radios);
  }

  Future<void> setEnabled({
    required String sessionId,
    required String device,
    required bool enabled,
  }) async {
    await _rpc.call(
      sessionId: sessionId,
      object: 'network.wireless',
      method: enabled ? 'up' : 'down',
      arguments: {'device': device},
    );
  }

  WirelessInterface _mapInterface(Map value) {
    final config = value['config'] is Map ? value['config'] as Map : const {};
    final status = value['status'] is Map ? value['status'] as Map : const {};
    return WirelessInterface(
      name: _string(value['ifname']).isNotEmpty
          ? _string(value['ifname'])
          : _string(value['section']),
      ssid: _string(config['ssid']),
      mode: _string(config['mode']),
      encryption: _string(config['encryption']),
      network: _string(config['network']),
      up: status['up'] == true,
    );
  }

  String _string(dynamic value) => value == null ? '' : value.toString();
}
