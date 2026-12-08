import '../../../core/network/router_rpc_client.dart';

class RouterInterface {
  const RouterInterface({
    required this.name,
    required this.isUp,
    required this.device,
    required this.ipv4Address,
    required this.ipv6Addresses,
    required this.protocol,
  });

  final String name;
  final bool isUp;
  final String device;
  final String ipv4Address;
  final List<String> ipv6Addresses;
  final String protocol;
  bool get supportsDhcpRenew => protocol == 'dhcp';
}

class RouterClient {
  const RouterClient({
    required this.hostname,
    required this.ipAddress,
    required this.macAddress,
    required this.expiresIn,
  });

  final String hostname;
  final String ipAddress;
  final String macAddress;
  final int? expiresIn;
}

class RouterOverview {
  const RouterOverview({
    required this.model,
    required this.boardName,
    required this.firmware,
    required this.kernel,
    required this.hostname,
    required this.uptime,
    required this.localTime,
    required this.interfaces,
    required this.clients,
    this.loadAverage = const [],
    this.memoryTotal = 0,
    this.memoryFree = 0,
    this.swapTotal = 0,
    this.swapFree = 0,
  });

  final String model;
  final String boardName;
  final String firmware;
  final String kernel;
  final String hostname;
  final int? uptime;
  final int? localTime;
  final List<RouterInterface> interfaces;
  final List<RouterClient> clients;
  final List<double> loadAverage;
  final int memoryTotal;
  final int memoryFree;
  final int swapTotal;
  final int swapFree;

  int get memoryUsed => (memoryTotal - memoryFree).clamp(0, memoryTotal).toInt();
  int get swapUsed => (swapTotal - swapFree).clamp(0, swapTotal).toInt();
}

/// Maps version-dependent ubus payloads into stable application models.
class RouterOverviewDataSource {
  const RouterOverviewDataSource(this._rpc);

  final RouterRpcClient _rpc;

  Future<RouterOverview> load(String sessionId) async {
    final results = await Future.wait([
      _optionalCall(sessionId, 'system', 'board'),
      _optionalCall(sessionId, 'system', 'info'),
      _optionalCall(sessionId, 'network.interface', 'dump'),
      _optionalCall(sessionId, 'dhcp', 'ipv4leases'),
    ]);

    final board = results[0];
    final system = results[1];
    final network = results[2];
    final leases = results[3];

    final interfacePayload = network['interface'];
    final interfaces = interfacePayload is List
        ? interfacePayload.whereType<Map>().map(_mapInterface).toList()
        : <RouterInterface>[];

    final leasePayload = leases['device'];
    final clients = leasePayload is List
        ? leasePayload.whereType<Map>().map(_mapClient).toList()
        : <RouterClient>[];

    return RouterOverview(
      model: _string(board['model']),
      boardName: _string(board['board_name']),
      firmware: _releaseString(board['release']),
      kernel: _string(board['kernel']),
      hostname: _string(system['hostname']),
      uptime: _integer(system['uptime']),
      localTime: _integer(system['localtime']),
      interfaces: List.unmodifiable(interfaces),
      clients: List.unmodifiable(clients),
      loadAverage: _loadAverage(system['load']),
      memoryTotal: _nestedInteger(system, 'memory', 'total'),
      memoryFree: _nestedInteger(system, 'memory', 'free'),
      swapTotal: _nestedInteger(system, 'swap', 'total'),
      swapFree: _nestedInteger(system, 'swap', 'free'),
    );
  }

  Future<Map<String, dynamic>> _optionalCall(
    String sessionId,
    String object,
    String method,
  ) async {
    try {
      return await _rpc.call(
        sessionId: sessionId,
        object: object,
        method: method,
      );
    } catch (_) {
      // Optional services vary by OpenWrt release and rpcd ACL.
      return const {};
    }
  }

  RouterInterface _mapInterface(Map value) {
    final addresses = value['ipv4-address'];
    var address = '';
    if (addresses is List && addresses.isNotEmpty && addresses.first is Map) {
      address = _string((addresses.first as Map)['address']);
    }
    return RouterInterface(
      name: _string(value['interface']),
      isUp: value['up'] == true,
      device: _string(value['device']),
      ipv4Address: address,
      ipv6Addresses: _addresses(value['ipv6-address']),
      protocol: _string(value['proto']),
    );
  }

  List<String> _addresses(dynamic value) {
    if (value is! List) return const [];
    return List.unmodifiable(value.whereType<Map>()
        .map((entry) => _string(entry['address']))
        .where((address) => address.isNotEmpty));
  }

  Future<void> renewDhcp({required String sessionId, required String interfaceName}) async {
    final name = interfaceName.trim();
    if (!RegExp(r'^[a-zA-Z0-9_]+
        hostname: _string(value['hostname']),
        ipAddress: _string(value['ipaddr']),
        macAddress: _string(value['macaddr']),
        expiresIn: _integer(value['expires']),
      );

  List<double> _loadAverage(dynamic value) {
    if (value is! List) return const [];
    return value.whereType<num>().map((item) => item / 65536).toList();
  }

  int _nestedInteger(Map<String, dynamic> source, String group, String key) {
    final value = source[group];
    if (value is! Map) return 0;
    return _integer(value[key]) ?? 0;
  }

  String _releaseString(dynamic value) {
    if (value is Map) {
      final distribution = _string(value['distribution']);
      final version = _string(value['version']);
      final revision = _string(value['revision']);
      return [distribution, version, revision]
          .where((part) => part.isNotEmpty)
          .join(' ');
    }
    return _string(value);
  }

  String _string(dynamic value) =>
      value == null ? '' : value.toString();

  int? _integer(dynamic value) {
    if (value is int) return value;
    return value == null ? null : int.tryParse(value.toString());
  }
}
).hasMatch(name)) {
      throw ArgumentError('Invalid network interface name');
    }
    await _rpc.call(sessionId: sessionId, object: 'network.interface.$name', method: 'renew');
  }

  RouterClient _mapClient(Map value) => RouterClient(
        hostname: _string(value['hostname']),
        ipAddress: _string(value['ipaddr']),
        macAddress: _string(value['macaddr']),
        expiresIn: _integer(value['expires']),
      );

  List<double> _loadAverage(dynamic value) {
    if (value is! List) return const [];
    return value.whereType<num>().map((item) => item / 65536).toList();
  }

  int _nestedInteger(Map<String, dynamic> source, String group, String key) {
    final value = source[group];
    if (value is! Map) return 0;
    return _integer(value[key]) ?? 0;
  }

  String _releaseString(dynamic value) {
    if (value is Map) {
      final distribution = _string(value['distribution']);
      final version = _string(value['version']);
      final revision = _string(value['revision']);
      return [distribution, version, revision]
          .where((part) => part.isNotEmpty)
          .join(' ');
    }
    return _string(value);
  }

  String _string(dynamic value) =>
      value == null ? '' : value.toString();

  int? _integer(dynamic value) {
    if (value is int) return value;
    return value == null ? null : int.tryParse(value.toString());
  }
}
