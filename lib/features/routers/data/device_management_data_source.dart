import 'package:flutter/foundation.dart';

import '../../../core/network/router_rpc_client.dart';

@immutable
class StaticDhcpLease {
  const StaticDhcpLease({
    required this.section,
    required this.name,
    required this.macAddress,
    required this.ipAddress,
  });

  final String section;
  final String name;
  final String macAddress;
  final String ipAddress;
}

/// Manages persistent DHCP host reservations in OpenWrt's dhcp UCI package.
class DeviceManagementDataSource {
  const DeviceManagementDataSource(this._rpc);

  final RouterRpcClient _rpc;

  Future<List<StaticDhcpLease>> load(String sessionId) async {
    final result = await _rpc.call(
      sessionId: sessionId,
      object: 'uci',
      method: 'get',
      arguments: {'config': 'dhcp'},
    );
    final values = result['values'];
    if (values is! Map) return const [];
    final leases = <StaticDhcpLease>[];
    for (final entry in values.entries) {
      final section = entry.key.toString();
      final value = entry.value;
      if (value is! Map || value['.type'] != 'host') continue;
      final mac = _string(value['mac']).toUpperCase();
      final ip = _string(value['ip']);
      if (mac.isEmpty || ip.isEmpty) continue;
      leases.add(StaticDhcpLease(
        section: section,
        name: _string(value['name']),
        macAddress: mac,
        ipAddress: ip,
      ));
    }
    leases.sort((a, b) => a.ipAddress.compareTo(b.ipAddress));
    return List.unmodifiable(leases);
  }

  Future<void> add({
    required String sessionId,
    required String name,
    required String macAddress,
    required String ipAddress,
  }) async {
    final normalizedName = name.trim();
    final mac = macAddress.trim().toUpperCase();
    final ip = ipAddress.trim();
    _validate(normalizedName, mac, ip);
    await _ensureUnique(sessionId, mac, ip);
    final result = await _rpc.call(
      sessionId: sessionId,
      object: 'uci',
      method: 'add',
      arguments: {'config': 'dhcp', 'type': 'host'},
    );
    final section = _string(result['section']);
    if (!RegExp(r'^[a-zA-Z0-9_]+$').hasMatch(section)) {
      throw StateError('Router did not return a valid DHCP host section');
    }
    await _rpc.call(
      sessionId: sessionId,
      object: 'uci',
      method: 'set',
      arguments: {
        'config': 'dhcp',
        'section': section,
        'values': {'name': normalizedName, 'mac': mac, 'ip': ip},
      },
    );
    await _commit(sessionId);
  }

  Future<void> update({
    required String sessionId,
    required StaticDhcpLease lease,
    required String name,
    required String macAddress,
    required String ipAddress,
  }) async {
    final section = lease.section.trim();
    if (!RegExp(r'^[a-zA-Z0-9_]+$').hasMatch(section)) {
      throw ArgumentError('Invalid DHCP host section');
    }
    final normalizedName = name.trim();
    final mac = macAddress.trim().toUpperCase();
    final ip = ipAddress.trim();
    _validate(normalizedName, mac, ip);
    await _ensureUnique(sessionId, mac, ip, excludingSection: section);
    await _rpc.call(
      sessionId: sessionId,
      object: 'uci',
      method: 'set',
      arguments: {
        'config': 'dhcp',
        'section': section,
        'values': {'name': normalizedName, 'mac': mac, 'ip': ip},
      },
    );
    await _commit(sessionId);
  }

  Future<void> remove({
    required String sessionId,
    required StaticDhcpLease lease,
  }) async {
    final section = lease.section.trim();
    if (!RegExp(r'^[a-zA-Z0-9_]+$').hasMatch(section)) {
      throw ArgumentError('Invalid DHCP host section');
    }
    await _rpc.call(
      sessionId: sessionId,
      object: 'uci',
      method: 'delete',
      arguments: {'config': 'dhcp', 'section': section},
    );
    await _commit(sessionId);
  }

  Future<void> _commit(String sessionId) async {
    await _rpc.call(
      sessionId: sessionId,
      object: 'uci',
      method: 'commit',
      arguments: {'config': 'dhcp'},
    );
    await _rpc.call(
      sessionId: sessionId,
      object: 'uci',
      method: 'reload_config',
    );
  }

  Future<void> _ensureUnique(
    String sessionId,
    String mac,
    String ip, {
    String? excludingSection,
  }) async {
    final existing = await load(sessionId);
    for (final lease in existing) {
      if (lease.section == excludingSection) continue;
      if (lease.macAddress == mac) {
        throw ArgumentError('This MAC address already has a static reservation');
      }
      if (lease.ipAddress == ip) {
        throw ArgumentError('This IPv4 address is already reserved');
      }
    }
  }

  void _validate(String name, String mac, String ip) {
    if (name.isEmpty || name.length > 64 ||
        name.contains(RegExp(r'[\x00-\x1F\x7F]'))) {
      throw ArgumentError('Device name must contain 1–64 printable characters');
    }
    final firstOctet = int.tryParse(mac.split(':').first, radix: 16);
    if (!RegExp(r'^(?:[0-9A-F]{2}:){5}[0-9A-F]{2}
      throw ArgumentError('Enter a valid unicast MAC address');
    }
    if (!_isIpv4(ip)) throw ArgumentError('Enter a valid IPv4 address');
    final firstOctet = int.parse(ip.split('.').first);
    if (firstOctet == 0 || firstOctet == 127 || firstOctet >= 224 || ip == '255.255.255.255') {
      throw ArgumentError('This IPv4 address cannot be used for a DHCP reservation');
    }
  }

  bool _isIpv4(String value) {
    final parts = value.split('.');
    if (parts.length != 4) return false;
    for (final part in parts) {
      final number = int.tryParse(part);
      if (number == null || number < 0 || number > 255 ||
          (part.length > 1 && part.startsWith('0'))) {
        return false;
      }
    }
    return true;
  }

  String _string(dynamic value) => value == null ? '' : value.toString();
}
).hasMatch(mac) ||
        firstOctet == null ||
        firstOctet.isOdd ||
        mac == '00:00:00:00:00:00') {
      throw ArgumentError('Enter a valid unicast MAC address');
    }
    if (!_isIpv4(ip)) throw ArgumentError('Enter a valid IPv4 address');
  }

  bool _isIpv4(String value) {
    final parts = value.split('.');
    if (parts.length != 4) return false;
    for (final part in parts) {
      final number = int.tryParse(part);
      if (number == null || number < 0 || number > 255 ||
          (part.length > 1 && part.startsWith('0'))) {
        return false;
      }
    }
    return true;
  }

  String _string(dynamic value) => value == null ? '' : value.toString();
}
