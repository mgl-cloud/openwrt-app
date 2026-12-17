import 'dart:convert';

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
    required this.section,
    required this.ssid,
    required this.mode,
    required this.encryption,
    required this.network,
    required this.up,
  });

  final String name;
  final String section;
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

  /// Updates radio-level UCI options. The driver remains authoritative for
  /// regulatory and hardware-specific channel constraints.
  Future<void> setRadioSettings({
    required String sessionId,
    required String device,
    required String channel,
    required String bandwidth,
    String? country,
  }) async {
    _validateSection(device);
    final normalizedChannel = channel.trim().toLowerCase();
    if (normalizedChannel != 'auto') {
      final number = int.tryParse(normalizedChannel);
      if (number == null || number < 1 || number > 233) {
        throw ArgumentError('Channel must be auto or a valid channel number');
      }
    }
    const supportedBandwidths = {
      'NOHT', 'HT20', 'HT40', 'HT40+', 'HT40-',
      'VHT20', 'VHT40', 'VHT80', 'VHT160',
      'HE20', 'HE40', 'HE80', 'HE160',
      'EHT20', 'EHT40', 'EHT80', 'EHT160', 'EHT320',
    };
    final normalizedBandwidth = bandwidth.trim().toUpperCase();
    if (!supportedBandwidths.contains(normalizedBandwidth)) {
      throw ArgumentError('Unsupported wireless channel width / mode');
    }
    final normalizedCountry = country?.trim().toUpperCase() ?? '';
    if (normalizedCountry.isNotEmpty &&
        !RegExp(r'^[A-Z]{2}    required String sessionId,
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

  Future<void> setSsid({
    required String sessionId,
    required String section,
    required String ssid,
  }) async {
    _validateSection(section);
    _validateSsid(ssid);
    final normalized = ssid;
    await _rpc.call(
      sessionId: sessionId,
      object: 'uci',
      method: 'set',
      arguments: {
        'config': 'wireless',
        'section': section,
        'values': {'ssid': normalized},
      },
    );
    await _rpc.call(
      sessionId: sessionId,
      object: 'uci',
      method: 'commit',
      arguments: {'config': 'wireless'},
    );
    await _rpc.call(
      sessionId: sessionId,
      object: 'network',
      method: 'reload',
    );
  }

  Future<void> setSecurity({
    required String sessionId,
    required String section,
    required String encryption,
    required String password,
  }) async {
    const supportedEncryption = {'none', 'psk2', 'sae', 'sae-mixed'};
    _validateSection(section);
    if (!supportedEncryption.contains(encryption)) {
      throw ArgumentError('Unsupported Wi-Fi encryption mode');
    }

    if (encryption != 'none') {
      final bytes = utf8.encode(password);
      final validPassphrase =
          bytes.length >= 8 &&
          bytes.length <= 63 &&
          !password.contains(RegExp(r'[\x00-\x1F\x7F]'));
      final validRawPsk =
          encryption == 'psk2' &&
          bytes.length == 64 &&
          RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(password);
      if (!validPassphrase && !validRawPsk) {
        throw ArgumentError(
          'Wi-Fi password must be 8–63 UTF-8 bytes; WPA2 also accepts a 64-digit hexadecimal PSK',
        );
      }
    } else if (password.isNotEmpty) {
      throw ArgumentError('Open networks cannot have a password');
    }

    if (encryption == 'none') {
      await _rpc.call(
        sessionId: sessionId,
        object: 'uci',
        method: 'delete',
        arguments: {
          'config': 'wireless',
          'section': section,
          'option': 'key',
        },
      );
    }
    await _rpc.call(
      sessionId: sessionId,
      object: 'uci',
      method: 'set',
      arguments: {
        'config': 'wireless',
        'section': section,
        'values': {
          'encryption': encryption,
          if (encryption != 'none') 'key': password,
        },
      },
    );
    await _rpc.call(
      sessionId: sessionId,
      object: 'uci',
      method: 'commit',
      arguments: {'config': 'wireless'},
    );
    await _rpc.call(
      sessionId: sessionId,
      object: 'network',
      method: 'reload',
    );
  }


  /// Applies SSID and security together in one UCI commit and network reload.
  Future<void> setSettings({
    required String sessionId,
    required String section,
    required String ssid,
    required String encryption,
    required String password,
  }) async {
    _validateSection(section);
    _validateSsid(ssid);
    final normalizedSsid = ssid;
    const supportedEncryption = {'none', 'psk2', 'sae', 'sae-mixed'};
    if (!supportedEncryption.contains(encryption)) {
      throw ArgumentError('Unsupported Wi-Fi encryption mode');
    }
    if (encryption != 'none') {
      final bytes = utf8.encode(password);
      final hasControlCharacter =
          password.codeUnits.any((code) => code < 32 || code == 127);
      final validPassphrase =
          bytes.length >= 8 && bytes.length <= 63 && !hasControlCharacter;
      final validRawPsk = encryption == 'psk2' &&
          bytes.length == 64 &&
          RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(password);
      if (!validPassphrase && !validRawPsk) {
        throw ArgumentError(
          'Wi-Fi password must be 8–63 UTF-8 bytes; WPA2 also accepts a 64-digit hexadecimal PSK',
        );
      }
    } else if (password.isNotEmpty) {
      throw ArgumentError('Open networks cannot have a password');
    }
    if (encryption == 'none') {
      await _rpc.call(
        sessionId: sessionId,
        object: 'uci',
        method: 'delete',
        arguments: {'config': 'wireless', 'section': section, 'option': 'key'},
      );
    }
    await _rpc.call(
      sessionId: sessionId,
      object: 'uci',
      method: 'set',
      arguments: {
        'config': 'wireless',
        'section': section,
        'values': {
          'ssid': normalizedSsid,
          'encryption': encryption,
          if (encryption != 'none') 'key': password,
        },
      },
    );
    await _rpc.call(
      sessionId: sessionId,
      object: 'uci',
      method: 'commit',
      arguments: {'config': 'wireless'},
    );
    await _rpc.call(
      sessionId: sessionId,
      object: 'network',
      method: 'reload',
    );
  }

  void _validateSection(String section) {
    if (!RegExp(r'^[A-Za-z0-9_]+$').hasMatch(section)) {
      throw ArgumentError('Invalid wireless configuration section');
    }
  }

  void _validateSsid(String ssid) {
    final bytes = utf8.encode(ssid);
    if (ssid.trim().isEmpty || bytes.length > 32 ||
        ssid.codeUnits.any((code) => code < 32 || code == 127)) {
      throw ArgumentError('SSID must contain 1 to 32 printable UTF-8 bytes');
    }
  }

  WirelessInterface _mapInterface(Map value) {
    final config = value['config'] is Map ? value['config'] as Map : const {};
    final status = value['status'] is Map ? value['status'] as Map : const {};
    return WirelessInterface(
      name: _string(value['ifname']).isNotEmpty
          ? _string(value['ifname'])
          : _string(value['section']),
      section: _string(value['section']),
      ssid: _string(config['ssid']),
      mode: _string(config['mode']),
      encryption: _string(config['encryption']),
      network: _string(config['network']),
      up: status['up'] == true,
    );
  }

  String _string(dynamic value) => value == null ? '' : value.toString();
}
).hasMatch(normalizedCountry)) {
      throw ArgumentError('Country must be a two-letter ISO country code');
    }
    await _rpc.call(
      sessionId: sessionId,
      object: 'uci',
      method: 'set',
      arguments: {
        'config': 'wireless',
        'section': device,
        'values': {
          'channel': normalizedChannel,
          'htmode': normalizedBandwidth,
          if (normalizedCountry.isNotEmpty) 'country': normalizedCountry,
        },
      },
    );
    await _rpc.call(
      sessionId: sessionId,
      object: 'uci',
      method: 'commit',
      arguments: {'config': 'wireless'},
    );
    await _rpc.call(
      sessionId: sessionId,
      object: 'network',
      method: 'reload',
    );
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

  Future<void> setSsid({
    required String sessionId,
    required String section,
    required String ssid,
  }) async {
    _validateSection(section);
    _validateSsid(ssid);
    final normalized = ssid;
    await _rpc.call(
      sessionId: sessionId,
      object: 'uci',
      method: 'set',
      arguments: {
        'config': 'wireless',
        'section': section,
        'values': {'ssid': normalized},
      },
    );
    await _rpc.call(
      sessionId: sessionId,
      object: 'uci',
      method: 'commit',
      arguments: {'config': 'wireless'},
    );
    await _rpc.call(
      sessionId: sessionId,
      object: 'network',
      method: 'reload',
    );
  }

  Future<void> setSecurity({
    required String sessionId,
    required String section,
    required String encryption,
    required String password,
  }) async {
    const supportedEncryption = {'none', 'psk2', 'sae', 'sae-mixed'};
    _validateSection(section);
    if (!supportedEncryption.contains(encryption)) {
      throw ArgumentError('Unsupported Wi-Fi encryption mode');
    }

    if (encryption != 'none') {
      final bytes = utf8.encode(password);
      final validPassphrase =
          bytes.length >= 8 &&
          bytes.length <= 63 &&
          !password.contains(RegExp(r'[\x00-\x1F\x7F]'));
      final validRawPsk =
          encryption == 'psk2' &&
          bytes.length == 64 &&
          RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(password);
      if (!validPassphrase && !validRawPsk) {
        throw ArgumentError(
          'Wi-Fi password must be 8–63 UTF-8 bytes; WPA2 also accepts a 64-digit hexadecimal PSK',
        );
      }
    } else if (password.isNotEmpty) {
      throw ArgumentError('Open networks cannot have a password');
    }

    if (encryption == 'none') {
      await _rpc.call(
        sessionId: sessionId,
        object: 'uci',
        method: 'delete',
        arguments: {
          'config': 'wireless',
          'section': section,
          'option': 'key',
        },
      );
    }
    await _rpc.call(
      sessionId: sessionId,
      object: 'uci',
      method: 'set',
      arguments: {
        'config': 'wireless',
        'section': section,
        'values': {
          'encryption': encryption,
          if (encryption != 'none') 'key': password,
        },
      },
    );
    await _rpc.call(
      sessionId: sessionId,
      object: 'uci',
      method: 'commit',
      arguments: {'config': 'wireless'},
    );
    await _rpc.call(
      sessionId: sessionId,
      object: 'network',
      method: 'reload',
    );
  }


  /// Applies SSID and security together in one UCI commit and network reload.
  Future<void> setSettings({
    required String sessionId,
    required String section,
    required String ssid,
    required String encryption,
    required String password,
  }) async {
    _validateSection(section);
    _validateSsid(ssid);
    final normalizedSsid = ssid;
    const supportedEncryption = {'none', 'psk2', 'sae', 'sae-mixed'};
    if (!supportedEncryption.contains(encryption)) {
      throw ArgumentError('Unsupported Wi-Fi encryption mode');
    }
    if (encryption != 'none') {
      final bytes = utf8.encode(password);
      final hasControlCharacter =
          password.codeUnits.any((code) => code < 32 || code == 127);
      final validPassphrase =
          bytes.length >= 8 && bytes.length <= 63 && !hasControlCharacter;
      final validRawPsk = encryption == 'psk2' &&
          bytes.length == 64 &&
          RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(password);
      if (!validPassphrase && !validRawPsk) {
        throw ArgumentError(
          'Wi-Fi password must be 8–63 UTF-8 bytes; WPA2 also accepts a 64-digit hexadecimal PSK',
        );
      }
    } else if (password.isNotEmpty) {
      throw ArgumentError('Open networks cannot have a password');
    }
    if (encryption == 'none') {
      await _rpc.call(
        sessionId: sessionId,
        object: 'uci',
        method: 'delete',
        arguments: {'config': 'wireless', 'section': section, 'option': 'key'},
      );
    }
    await _rpc.call(
      sessionId: sessionId,
      object: 'uci',
      method: 'set',
      arguments: {
        'config': 'wireless',
        'section': section,
        'values': {
          'ssid': normalizedSsid,
          'encryption': encryption,
          if (encryption != 'none') 'key': password,
        },
      },
    );
    await _rpc.call(
      sessionId: sessionId,
      object: 'uci',
      method: 'commit',
      arguments: {'config': 'wireless'},
    );
    await _rpc.call(
      sessionId: sessionId,
      object: 'network',
      method: 'reload',
    );
  }

  void _validateSection(String section) {
    if (!RegExp(r'^[A-Za-z0-9_]+$').hasMatch(section)) {
      throw ArgumentError('Invalid wireless configuration section');
    }
  }

  void _validateSsid(String ssid) {
    final bytes = utf8.encode(ssid);
    if (ssid.trim().isEmpty || bytes.length > 32 ||
        ssid.codeUnits.any((code) => code < 32 || code == 127)) {
      throw ArgumentError('SSID must contain 1 to 32 printable UTF-8 bytes');
    }
  }

  WirelessInterface _mapInterface(Map value) {
    final config = value['config'] is Map ? value['config'] as Map : const {};
    final status = value['status'] is Map ? value['status'] as Map : const {};
    return WirelessInterface(
      name: _string(value['ifname']).isNotEmpty
          ? _string(value['ifname'])
          : _string(value['section']),
      section: _string(value['section']),
      ssid: _string(config['ssid']),
      mode: _string(config['mode']),
      encryption: _string(config['encryption']),
      network: _string(config['network']),
      up: status['up'] == true,
    );
  }

  String _string(dynamic value) => value == null ? '' : value.toString();
}
