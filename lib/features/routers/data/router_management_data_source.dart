import '../../../core/network/router_rpc_client.dart';

class UciSection {
  const UciSection({
    required this.name,
    required this.type,
    required this.options,
  });

  final String name;
  final String type;
  final Map<String, dynamic> options;
}

class InterfaceTraffic {
  const InterfaceTraffic({
    required this.name,
    required this.rxBytes,
    required this.txBytes,
    required this.rxPackets,
    required this.txPackets,
  });

  final String name;
  final int rxBytes;
  final int txBytes;
  final int rxPackets;
  final int txPackets;
}

class RouterManagementDataSource {
  const RouterManagementDataSource(this._rpc);

  final RouterRpcClient _rpc;

  Future<List<UciSection>> loadSections(
    String sessionId,
    String config, {
    Set<String>? types,
  }) async {
    _validatePackage(config);
    final result = await _rpc.call(
      sessionId: sessionId,
      object: 'uci',
      method: 'get',
      arguments: {'config': config},
    );
    final values = result['values'];
    if (values is! Map) return const [];
    final sections = <UciSection>[];
    for (final entry in values.entries) {
      if (entry.value is! Map) continue;
      final options = Map<String, dynamic>.from(entry.value as Map);
      final type = _string(options.remove('.type'));
      if (types != null && !types.contains(type)) continue;
      sections.add(UciSection(
        name: entry.key.toString(),
        type: type,
        options: Map.unmodifiable(options),
      ));
    }
    return List.unmodifiable(sections);
  }

  Future<void> saveSection({
    required String sessionId,
    required String config,
    required String section,
    required Map<String, dynamic> values,
    bool reloadNetwork = false,
    bool reloadFirewall = false,
  }) async {
    _validatePackage(config);
    _validateSection(section);
    if (values.isEmpty) throw ArgumentError('No configuration values supplied');
    for (final key in values.keys) {
      if (!RegExp(r'^[a-zA-Z0-9_]+$').hasMatch(key)) {
        throw ArgumentError('Invalid UCI option name');
      }
    }
    await _rpc.call(
      sessionId: sessionId,
      object: 'uci',
      method: 'set',
      arguments: {
        'config': config,
        'section': section,
        'values': values,
      },
    );
    await _commit(sessionId, config);
    if (reloadNetwork) {
      await _rpc.call(
        sessionId: sessionId,
        object: 'network',
        method: 'reload',
      );
    }
    if (reloadFirewall) {
      await _rpc.call(
        sessionId: sessionId,
        object: 'firewall',
        method: 'reload',
      );
    }
  }

  Future<String> addSection({
    required String sessionId,
    required String config,
    required String type,
    required Map<String, dynamic> values,
    bool reloadFirewall = false,
  }) async {
    _validatePackage(config);
    if (!RegExp(r'^[a-zA-Z0-9_]+$').hasMatch(type)) {
      throw ArgumentError('Invalid UCI section type');
    }
    final result = await _rpc.call(
      sessionId: sessionId,
      object: 'uci',
      method: 'add',
      arguments: {'config': config, 'type': type},
    );
    final section = _string(result['section']);
    _validateSection(section);
    if (values.isNotEmpty) {
      await _rpc.call(
        sessionId: sessionId,
        object: 'uci',
        method: 'set',
        arguments: {
          'config': config,
          'section': section,
          'values': values,
        },
      );
    }
    await _commit(sessionId, config);
    if (reloadFirewall) {
      await _rpc.call(
        sessionId: sessionId,
        object: 'firewall',
        method: 'reload',
      );
    }
    return section;
  }

  Future<void> removeSection({
    required String sessionId,
    required String config,
    required String section,
    bool reloadFirewall = false,
  }) async {
    _validatePackage(config);
    _validateSection(section);
    await _rpc.call(
      sessionId: sessionId,
      object: 'uci',
      method: 'delete',
      arguments: {'config': config, 'section': section},
    );
    await _commit(sessionId, config);
    if (reloadFirewall) {
      await _rpc.call(
        sessionId: sessionId,
        object: 'firewall',
        method: 'reload',
      );
    }
  }

  Future<void> updateNetworkInterface({
    required String sessionId,
    required String section,
    required String protocol,
    String? ipAddress,
    String? netmask,
    String? gateway,
    List<String> dns = const [],
  }) async {
    _validateSection(section);
    const protocols = {'dhcp', 'static', 'none', 'pppoe'};
    if (!protocols.contains(protocol)) {
      throw ArgumentError('Unsupported network protocol');
    }
    final values = <String, dynamic>{'proto': protocol};
    if (protocol == 'static') {
      if (ipAddress == null || !_isIpv4(ipAddress)) {
        throw ArgumentError('Enter a valid IPv4 address');
      }
      if (netmask == null || !_isIpv4(netmask)) {
        throw ArgumentError('Enter a valid IPv4 netmask');
      }
      if (gateway != null && gateway.isNotEmpty && !_isIpv4(gateway)) {
        throw ArgumentError('Enter a valid IPv4 gateway');
      }
      if (dns.any((server) => !_isIpAddress(server))) {
        throw ArgumentError('Enter valid DNS server addresses');
      }
      values.addAll({
        'ipaddr': ipAddress,
        'netmask': netmask,
        if (gateway != null && gateway.isNotEmpty) 'gateway': gateway,
        'dns': dns,
      });
    } else if (protocol == 'dhcp') {
      values['peerdns'] = '1';
    }
    await saveSection(
      sessionId: sessionId,
      config: 'network',
      section: section,
      values: values,
      reloadNetwork: true,
    );
  }

  Future<void> updateSystemSettings({
    required String sessionId,
    required String section,
    required String hostname,
    required String timezone,
    required String zonename,
    required List<String> ntpServers,
  }) async {
    _validateSection(section);
    final host = hostname.trim();
    if (!RegExp(r'^(?=.{1,253}$)[a-zA-Z0-9](?:[a-zA-Z0-9-]*[a-zA-Z0-9])?$')
        .hasMatch(host)) {
      throw ArgumentError('Enter a valid hostname');
    }
    if (timezone.trim().isEmpty || zonename.trim().isEmpty) {
      throw ArgumentError('Timezone and zone name are required');
    }
    if (ntpServers.isEmpty ||
        ntpServers.any((server) =>
            server.trim().isEmpty ||
            server.contains(RegExp(r'[\s;\x00-\x1F]')))) {
      throw ArgumentError('Enter at least one valid NTP server');
    }
    await saveSection(
      sessionId: sessionId,
      config: 'system',
      section: section,
      values: {
        'hostname': host,
        'timezone': timezone.trim(),
        'zonename': zonename.trim(),
      },
    );
    final ntp = await loadSections(sessionId, 'system', types: {'timeserver'});
    if (ntp.isNotEmpty) {
      await saveSection(
        sessionId: sessionId,
        config: 'system',
        section: ntp.first.name,
        values: {'server': ntpServers},
      );
    }
  }

  Future<List<InterfaceTraffic>> loadTraffic(String sessionId) async {
    final dump = await _rpc.call(
      sessionId: sessionId,
      object: 'network.interface',
      method: 'dump',
    );
    final interfaces = dump['interface'];
    if (interfaces is! List) return const [];
    final result = <InterfaceTraffic>[];
    for (final value in interfaces.whereType<Map>()) {
      final name = _string(value['interface']);
      if (name.isEmpty) continue;
      final statistics = value['statistics'] is Map
          ? value['statistics'] as Map
          : const {};
      result.add(InterfaceTraffic(
        name: name,
        rxBytes: _integer(statistics['rx_bytes']),
        txBytes: _integer(statistics['tx_bytes']),
        rxPackets: _integer(statistics['rx_packets']),
        txPackets: _integer(statistics['tx_packets']),
      ));
    }
    return List.unmodifiable(result);
  }

  Future<void> _commit(String sessionId, String config) async {
    await _rpc.call(
      sessionId: sessionId,
      object: 'uci',
      method: 'commit',
      arguments: {'config': config},
    );
  }

  void _validatePackage(String value) {
    if (!RegExp(r'^[a-zA-Z0-9_]+$').hasMatch(value)) {
      throw ArgumentError('Invalid UCI package name');
    }
  }

  void _validateSection(String value) {
    if (!RegExp(r'^[a-zA-Z0-9_]+$').hasMatch(value)) {
      throw ArgumentError('Invalid UCI section name');
    }
  }

  bool _isIpv4(String value) {
    final parts = value.split('.');
    if (parts.length != 4) return false;
    return parts.every((part) {
      final number = int.tryParse(part);
      return number != null &&
          number >= 0 &&
          number <= 255 &&
          (part.length == 1 || !part.startsWith('0'));
    });
  }

  bool _isIpAddress(String value) =>
      _isIpv4(value) || (value.contains(':') && RegExp(r'^[0-9a-fA-F:]+$').hasMatch(value));

  String _string(dynamic value) => value == null ? '' : value.toString();

  int _integer(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }
}
