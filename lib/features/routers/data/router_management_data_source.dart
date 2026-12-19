import 'dart:io';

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
    required this.sampledAt,
  });

  final String name;
  final int rxBytes;
  final int txBytes;
  final int rxPackets;
  final int txPackets;
  final DateTime sampledAt;
}

class TrafficHistoryPoint {
  const TrafficHistoryPoint({
    required this.sampledAt,
    required this.rxBytesPerSecond,
    required this.txBytesPerSecond,
  });

  final DateTime sampledAt;
  final double rxBytesPerSecond;
  final double txBytesPerSecond;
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
    if (config == 'firewall') {
      final type = values.containsKey('src_dport') || values.containsKey('dest_ip')
          ? 'redirect'
          : 'rule';
      _validateFirewallValues(type, values);
    }
    if (config == 'system' || config == 'sqm') reloadNetwork = true;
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
    if (reloadNetwork || reloadFirewall) await _reloadConfig(sessionId);
  }

  Future<String> addSection({
    required String sessionId,
    required String config,
    required String type,
    required Map<String, dynamic> values,
    bool reloadFirewall = false,
  }) async {
    _validatePackage(config);
    if (config == 'firewall') _validateFirewallValues(type, values);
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
    if (reloadFirewall || config == 'system' || config == 'sqm') {
      await _reloadConfig(sessionId);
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
    if (reloadFirewall) await _reloadConfig(sessionId);
  }

  Future<void> updateNetworkInterface({
    required String sessionId,
    required String section,
    required String protocol,
    String? ipAddress,
    String? netmask,
    String? gateway,
    String? pppoeUsername,
    String? pppoePassword,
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
      if (netmask == null || !_isValidIpv4Netmask(netmask)) {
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
        if (dns.isNotEmpty) 'dns': dns,
      });
    } else if (protocol == 'dhcp') {
      values['peerdns'] = dns.isEmpty ? '1' : '0';
      if (dns.isNotEmpty && dns.any((server) => !_isIpAddress(server))) {
        throw ArgumentError('Enter valid DNS server addresses');
      }
      if (dns.isNotEmpty) values['dns'] = dns;
    } else if (protocol == 'pppoe') {
      final username = pppoeUsername?.trim() ?? '';
      final password = pppoePassword ?? '';
      if (username.isEmpty || password.isEmpty) {
        throw ArgumentError('PPPoE username and password are required');
      }
      if (dns.any((server) => !_isIpAddress(server))) {
        throw ArgumentError('Enter valid DNS server addresses');
      }
      values.addAll({
        'username': username,
        'password': password,
        'peerdns': dns.isEmpty ? '1' : '0',
        if (dns.isNotEmpty) 'dns': dns,
      });
    }
    final interfaces = await loadSections(
      sessionId,
      'network',
      types: {'interface'},
    );
    final current = interfaces.where((item) => item.name == section);
    if (current.isEmpty) {
      throw StateError('Network interface section does not exist');
    }

    // Protocol changes must remove options owned by the previous protocol.
    // Otherwise UCI retains stale static addresses or PPP credentials.
    const managedOptions = {
      'proto',
      'ipaddr',
      'netmask',
      'gateway',
      'dns',
      'username',
      'password',
      'peerdns',
    };
    final existingOptions = current.first.options;
    try {
      for (final option in managedOptions) {
        if (existingOptions.containsKey(option)) {
          await _rpc.call(
            sessionId: sessionId,
            object: 'uci',
            method: 'delete',
            arguments: {
              'config': 'network',
              'section': section,
              'option': option,
            },
          );
        }
      }
      await _rpc.call(
        sessionId: sessionId,
        object: 'uci',
        method: 'set',
        arguments: {
          'config': 'network',
          'section': section,
          'values': values,
        },
      );
      await _commit(sessionId, 'network');
      await _reloadConfig(sessionId);
    } catch (_) {
      try {
        await _restoreManagedOptions(
          sessionId: sessionId,
          config: 'network',
          section: section,
          managedOptions: managedOptions,
          originalOptions: existingOptions,
        );
      } catch (_) {
        // Keep the original apply error; rollback is best-effort.
      }
      rethrow;
    }
  }

  Future<void> updateDhcpServer({
    required String sessionId,
    required String section,
    required String start,
    required String limit,
    required String leaseTime,
    required bool enabled,
  }) async {
    _validateSection(section);
    final startValue = int.tryParse(start.trim());
    final limitValue = int.tryParse(limit.trim());
    if (startValue == null || startValue < 1 || startValue > 65535) {
      throw ArgumentError('DHCP pool start must be an integer from 1 to 65535');
    }
    if (limitValue == null || limitValue < 1 || limitValue > 65535) {
      throw ArgumentError('DHCP pool size must be an integer from 1 to 65535');
    }
    final normalizedLease = leaseTime.trim().toLowerCase();
    if (!RegExp(r'^(?:infinite|[1-9][0-9]*[smhd])$').hasMatch(normalizedLease)) {
      throw ArgumentError('Lease time must use seconds, minutes, hours, days or infinite');
    }
    final sections = await loadSections(sessionId, 'dhcp', types: {'dhcp'});
    if (!sections.any((item) => item.name == section)) {
      throw StateError('DHCP server section does not exist');
    }
    final original = sections.firstWhere((item) => item.name == section).options;
    const managedOptions = {'start', 'limit', 'leasetime', 'ignore'};
    try {
      await _rpc.call(
        sessionId: sessionId,
        object: 'uci',
        method: 'set',
        arguments: {
          'config': 'dhcp',
          'section': section,
          'values': {
            'start': startValue.toString(),
            'limit': limitValue.toString(),
            'leasetime': normalizedLease,
            'ignore': enabled ? '0' : '1',
          },
        },
      );
      await _commit(sessionId, 'dhcp');
      await _reloadConfig(sessionId);
    } catch (_) {
      try {
        await _restoreManagedOptions(
          sessionId: sessionId,
          config: 'dhcp',
          section: section,
          managedOptions: managedOptions,
          originalOptions: original,
        );
      } catch (_) {
        // Keep the original apply error; rollback is best-effort.
      }
      rethrow;
    }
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
    final normalizedServers =
        ntpServers.map((server) => server.trim()).toList();
    if (normalizedServers.any((server) =>
        !RegExp(r'^[a-zA-Z0-9._:-]{1,253}$').hasMatch(server))) {
      throw ArgumentError('NTP servers must be valid hostnames or IP addresses');
    }

    // Stage system and NTP changes before one commit and one reload.
    final ntp = await loadSections(sessionId, 'system', types: {'timeserver'});
    await _rpc.call(
      sessionId: sessionId,
      object: 'uci',
      method: 'set',
      arguments: {
        'config': 'system',
        'section': section,
        'values': {
          'hostname': host,
          'timezone': timezone.trim(),
          'zonename': zonename.trim(),
        },
      },
    );
    if (ntp.isNotEmpty) {
      await _rpc.call(
        sessionId: sessionId,
        object: 'uci',
        method: 'set',
        arguments: {
          'config': 'system',
          'section': ntp.first.name,
          'values': {'server': normalizedServers},
        },
      );
    } else {
      final created = await _rpc.call(
        sessionId: sessionId,
        object: 'uci',
        method: 'add',
        arguments: {'config': 'system', 'type': 'timeserver'},
      );
      final ntpSection = _string(created['section']);
      _validateSection(ntpSection);
      await _rpc.call(
        sessionId: sessionId,
        object: 'uci',
        method: 'set',
        arguments: {
          'config': 'system',
          'section': ntpSection,
          'values': {'server': normalizedServers},
        },
      );
    }
    await _commit(sessionId, 'system');
    await _reloadConfig(sessionId);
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
        sampledAt: DateTime.now(),
      ));
    }
    return List.unmodifiable(result);
  }

  Future<void> _restoreManagedOptions({
    required String sessionId,
    required String config,
    required String section,
    required Set<String> managedOptions,
    required Map<String, dynamic> originalOptions,
  }) async {
    // First discard any staged partial transaction, then restore the exact
    // previously persisted values even if the failed apply already committed.
    await _rpc.call(
      sessionId: sessionId,
      object: 'uci',
      method: 'revert',
      arguments: {'config': config},
    );
    final persisted = await loadSections(sessionId, config);
    final current = persisted.where((item) => item.name == section);
    if (current.isEmpty) {
      throw StateError('Section disappeared during rollback');
    }
    for (final option in managedOptions) {
      if (current.first.options.containsKey(option) &&
          !originalOptions.containsKey(option)) {
        await _rpc.call(
          sessionId: sessionId,
          object: 'uci',
          method: 'delete',
          arguments: {
            'config': config,
            'section': section,
            'option': option,
          },
        );
      }
    }
    final restore = <String, dynamic>{
      for (final option in managedOptions)
        if (originalOptions.containsKey(option))
          option: originalOptions[option],
    };
    if (restore.isNotEmpty) {
      await _rpc.call(
        sessionId: sessionId,
        object: 'uci',
        method: 'set',
        arguments: {
          'config': config,
          'section': section,
          'values': restore,
        },
      );
    }
    await _commit(sessionId, config);
    await _reloadConfig(sessionId);
  }

  Future<void> _reloadConfig(String sessionId) async {
    await _rpc.call(
      sessionId: sessionId,
      object: 'uci',
      method: 'reload_config',
    );
  }

  void _validateFirewallValues(String type, Map<String, dynamic> values) {
    if (type != 'rule' && type != 'redirect') {
      throw ArgumentError('Only firewall rules and port forwards are supported');
    }
    final allowed = type == 'rule'
        ? {'name', 'src', 'dest', 'proto', 'target', 'dest_port', 'enabled'}
        : {
            'name',
            'src',
            'dest',
            'proto',
            'target',
            'src_dport',
            'dest_ip',
            'dest_port',
            'enabled',
          };
    if (values.keys.any((key) => !allowed.contains(key))) {
      throw ArgumentError('Unsupported firewall option');
    }
    final enabled = values['enabled'];
    if (enabled != null && enabled != '0' && enabled != '1' && enabled != 0 && enabled != 1 && enabled != false && enabled != true) {
      throw ArgumentError('Firewall enabled must be a boolean or 0/1');
    }
    final name = values['name']?.toString() ?? '';
    if (name.isNotEmpty &&
        (name.length > 64 ||
            name.contains(RegExp(r'[\x00-\x1F\x7F]')))) {
      throw ArgumentError(
        'Firewall entry name must be printable and at most 64 characters',
      );
    }
    for (final key in ['src', 'dest']) {
      final zone = values[key]?.toString() ?? '';
      if (zone.isNotEmpty &&
          !RegExp(r'^[a-zA-Z0-9_*.-]{1,32}$').hasMatch(zone)) {
        throw ArgumentError('Invalid firewall zone');
      }
    }
    const protocols = {
      'tcp',
      'udp',
      'tcp udp',
      'all',
      'icmp',
      'esp',
      'ah',
      'udplite',
      'sctp',
    };
    final protocol = values['proto']?.toString() ?? 'tcp';
    if (!protocols.contains(protocol)) {
      throw ArgumentError('Unsupported firewall protocol');
    }
    final target = values['target']?.toString() ??
        (type == 'redirect' ? 'DNAT' : 'ACCEPT');
    final targets = type == 'redirect'
        ? {'DNAT'}
        : {'ACCEPT', 'REJECT', 'DROP'};
    if (!targets.contains(target)) {
      throw ArgumentError('Unsupported firewall target');
    }
    final portKeys =
        type == 'redirect' ? ['src_dport', 'dest_port'] : ['dest_port'];
    for (final key in portKeys) {
      final value = values[key]?.toString() ?? '';
      if (value.isNotEmpty && !_validPort(value)) {
        throw ArgumentError('Invalid port or port range');
      }
    }
    if (type == 'redirect') {
      final address = values['dest_ip']?.toString() ?? '';
      if (!_isIpv4(address)) {
        throw ArgumentError(
          'Port forwarding requires a valid internal IPv4 address',
        );
      }
      if ((values['src_dport']?.toString() ?? '').isEmpty ||
          (values['dest_port']?.toString() ?? '').isEmpty) {
        throw ArgumentError('External and internal ports are required');
      }
    }
  }

  bool _validPort(String value) {
    final parts = value.split('-');
    if (parts.length > 2) return false;
    final numbers = parts.map(int.tryParse).toList();
    if (numbers.any(
      (number) => number == null || number < 1 || number > 65535,
    )) {
      return false;
    }
    return numbers.length == 1 || numbers[0]! <= numbers[1]!;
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

  bool _isValidIpv4Netmask(String value) {
    if (!_isIpv4(value)) return false;
    final octets = value.split('.').map(int.parse).toList();
    final bits = octets
        .map((octet) => octet.toRadixString(2).padLeft(8, '0'))
        .join();
    final firstZero = bits.indexOf('0');
    return firstZero == -1 || !bits.substring(firstZero).contains('1');
  }

  bool _isIpAddress(String value) {
    final address = InternetAddress.tryParse(value);
    return address != null;
  }

  String _string(dynamic value) => value == null ? '' : value.toString();

  int _integer(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }
}
