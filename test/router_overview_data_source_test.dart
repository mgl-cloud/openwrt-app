import 'package:flutter_test/flutter_test.dart';
import 'package:openwrt_app/core/network/router_rpc_client.dart';
import 'package:openwrt_app/features/routers/data/router_overview_data_source.dart';

void main() {
  group('RouterOverviewDataSource', () {
    test('renews DHCP on the requested interface', () async {
      final rpc = _RecordingRpcClient();
      final source = RouterOverviewDataSource(rpc);

      await source.renewDhcp(
        sessionId: 'session',
        interfaceName: ' wan ',
      );

      expect(rpc.calls, [
        (
          sessionId: 'session',
          object: 'network.interface.wan',
          method: 'renew',
        ),
      ]);
    });

    test('rejects unsafe DHCP interface names before making an RPC call',
        () async {
      final rpc = _RecordingRpcClient();
      final source = RouterOverviewDataSource(rpc);

      await expectLater(
        source.renewDhcp(
          sessionId: 'session',
          interfaceName: '../wan',
        ),
        throwsArgumentError,
      );
      expect(rpc.calls, isEmpty);
    });

    test('brings a network interface up or down using its ubus object', () async {
      final rpc = _RecordingRpcClient();
      final source = RouterOverviewDataSource(rpc);
      await source.setInterfaceEnabled(
        sessionId: 'session', interfaceName: 'lan', enabled: false,
      );
      await source.setInterfaceEnabled(
        sessionId: 'session', interfaceName: 'wan', enabled: true,
      );
      expect(rpc.calls.map((call) => (call.object, call.method)), [
        ('network.interface.lan', 'down'),
        ('network.interface.wan', 'up'),
      ]);
    });

    test('rejects unsafe interface names before making an RPC call', () async {
      final rpc = _RecordingRpcClient();
      await expectLater(
        RouterOverviewDataSource(rpc).setInterfaceEnabled(
          sessionId: 'session', interfaceName: '../lan', enabled: false,
        ),
        throwsArgumentError,
      );
      expect(rpc.calls, isEmpty);
    });

    test('maps system, interface and DHCP data into app models', () async {
      final source = RouterOverviewDataSource(_FakeRpcClient());

      final overview = await source.load('session');

      expect(overview.model, 'Test Router');
      expect(overview.hostname, 'openwrt');
      expect(overview.loadAverage, [1.0, 0.5, 0.25]);
      expect(overview.memoryTotal, 1024 * 1024 * 128);
      expect(overview.memoryUsed, 1024 * 1024 * 48);
      expect(overview.swapTotal, 1024 * 1024 * 64);
      expect(overview.swapUsed, 1024 * 1024 * 16);
      expect(overview.interfaces, hasLength(1));
      expect(overview.interfaces.single.name, 'lan');
      expect(overview.interfaces.single.ipv4Address, '192.168.1.1');
      expect(overview.interfaces.single.ipv6Addresses, ['fd00::1']);
      expect(overview.interfaces.single.protocol, 'dhcp');
      expect(overview.interfaces.single.supportsDhcpRenew, isTrue);
      expect(overview.clients, hasLength(1));
      expect(overview.clients.single.hostname, 'laptop');
      expect(overview.clients.single.macAddress, 'AA:BB:CC:DD:EE:FF');
      expect(overview.clients.single.connectionType, 'Wi-Fi');
      expect(overview.clients.single.signalDbm, -55);
    });
  });
}

class _FakeRpcClient implements RouterRpcClient {
  @override
  Future<Map<String, dynamic>> call({
    required String sessionId,
    required String object,
    required String method,
    Map<String, dynamic> arguments = const {},
  }) async {
    if (object == 'system' && method == 'board') {
      return {
        'model': 'Test Router',
        'board_name': 'test,router',
        'kernel': '6.6.0',
        'release': {
          'distribution': 'OpenWrt',
          'version': '24.10.0',
          'revision': 'r123',
        },
      };
    }
    if (object == 'system' && method == 'info') {
      return {
        'hostname': 'openwrt',
        'uptime': 1200,
        'localtime': 1700000000,
        'load': [65536, 32768, 16384],
        'memory': {'total': 134217728, 'free': 83886080},
        'swap': {'total': 67108864, 'free': 50331648},
      };
    }
    if (object == 'network.interface' && method == 'dump') {
      return {
        'interface': [
          {
            'interface': 'lan',
            'up': true,
            'device': 'br-lan',
            'proto': 'dhcp',
            'ipv6-address': [
              {'address': 'fd00::1'},
            ],
            'ipv4-address': [
              {'address': '192.168.1.1'},
            ],
          },
        ],
      };
    }
    if (object == 'network.wireless' && method == 'status') {
      return {
        'radio0': {
          'interfaces': [{'ifname': 'wlan0'}],
        },
      };
    }
    if (object == 'iwinfo' && method == 'assoclist') {
      return {
        'results': [
          {'mac': 'AA:BB:CC:DD:EE:FF', 'signal': -55},
        ],
      };
    }
    if (object == 'dhcp' && method == 'ipv4leases') {
      return {
        'device': [
          {
            'hostname': 'laptop',
            'ipaddr': '192.168.1.100',
            'macaddr': 'AA:BB:CC:DD:EE:FF',
            'expires': 300,
          },
        ],
      };
    }
    return const {};
  }
}

class _RecordingRpcClient implements RouterRpcClient {
  final calls = <({
    String sessionId,
    String object,
    String method,
  })>[];

  @override
  Future<Map<String, dynamic>> call({
    required String sessionId,
    required String object,
    required String method,
    Map<String, dynamic> arguments = const {},
  }) async {
    calls.add((
      sessionId: sessionId,
      object: object,
      method: method,
    ));
    return const {};
  }
}
