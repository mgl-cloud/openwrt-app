import 'package:flutter_test/flutter_test.dart';
import 'package:openwrt_app/core/network/router_rpc_client.dart';
import 'package:openwrt_app/features/routers/data/device_management_data_source.dart';

void main() {
  group('DeviceManagementDataSource', () {
    test('maps static DHCP host reservations', () async {
      final rpc = _Rpc();
      rpc.getResult = {
        'values': {
          'cfg001': {
            '.type': 'host',
            'name': 'NAS',
            'mac': 'aa:bb:cc:dd:ee:ff',
            'ip': '192.168.1.20',
          },
          'cfg002': {'.type': 'interface'},
        },
      };
      final leases = await DeviceManagementDataSource(rpc).load('sid');
      expect(leases, hasLength(1));
      expect(leases.single.section, 'cfg001');
      expect(leases.single.name, 'NAS');
      expect(leases.single.macAddress, 'AA:BB:CC:DD:EE:FF');
    });

    test('sorts reservations by numeric IPv4 address', () async {
      final rpc = _Rpc()
        ..getResult = {
          'values': {
            'cfg100': {
              '.type': 'host',
              'name': 'Hundred',
              'mac': 'AA:BB:CC:DD:EE:10',
              'ip': '192.168.1.100',
            },
            'cfg020': {
              '.type': 'host',
              'name': 'Twenty',
              'mac': 'AA:BB:CC:DD:EE:20',
              'ip': '192.168.1.20',
            },
            'cfg003': {
              '.type': 'host',
              'name': 'Three',
              'mac': 'AA:BB:CC:DD:EE:30',
              'ip': '192.168.1.3',
            },
          },
        };
      final leases = await DeviceManagementDataSource(rpc).load('sid');
      expect(
        leases.map((lease) => lease.ipAddress),
        ['192.168.1.3', '192.168.1.20', '192.168.1.100'],
      );
    });

    test('ignores malformed IP values returned by router configuration', () async {
      final rpc = _Rpc()
        ..getResult = {
          'values': {
            'valid': {
              '.type': 'host',
              'name': 'NAS',
              'mac': 'AA:BB:CC:DD:EE:FF',
              'ip': '192.168.1.20',
            },
            'short': {
              '.type': 'host',
              'name': 'Broken short address',
              'mac': 'AA:BB:CC:DD:EE:01',
              'ip': '192.168.1',
            },
            'text': {
              '.type': 'host',
              'name': 'Broken text address',
              'mac': 'AA:BB:CC:DD:EE:02',
              'ip': 'not-an-ip',
            },
            'empty': {
              '.type': 'host',
              'name': 'Empty address',
              'mac': 'AA:BB:CC:DD:EE:03',
              'ip': '',
            },
          },
        };

      final leases = await DeviceManagementDataSource(rpc).load('sid');

      expect(leases, hasLength(1));
      expect(leases.single.ipAddress, '192.168.1.20');
    });

    test('creates and commits a validated static reservation', () async {
      final rpc = _Rpc()..addResult = {'section': 'cfg123'};
      await DeviceManagementDataSource(rpc).add(
        sessionId: 'sid',
        name: 'NAS',
        macAddress: 'aa:bb:cc:dd:ee:ff',
        ipAddress: '192.168.1.20',
      );
      expect(rpc.calls.map((call) => call['method']), [
        'get', 'add', 'set', 'commit', 'reload_config',
      ]);
      expect(rpc.calls[2]['arguments']['values'], {
        'name': 'NAS',
        'mac': 'AA:BB:CC:DD:EE:FF',
        'ip': '192.168.1.20',
      });
    });

    test('rejects malformed addresses without making RPC calls', () async {
      final rpc = _Rpc();
      await expectLater(
        DeviceManagementDataSource(rpc).add(
          sessionId: 'sid',
          name: 'NAS',
          macAddress: 'not-a-mac',
          ipAddress: '192.168.1.20',
        ),
        throwsArgumentError,
      );
      await expectLater(
        DeviceManagementDataSource(rpc).add(
          sessionId: 'sid',
          name: 'NAS',
          macAddress: 'AA:BB:CC:DD:EE:FF',
          ipAddress: '192.168.001.20',
        ),
        throwsArgumentError,
      );
      expect(rpc.calls, isEmpty);
    });

    test('rejects multicast MAC addresses and reserved IPv4 values', () async {
      final rpc = _Rpc();
      for (final mac in ['01:00:5E:00:00:01', 'FF:FF:FF:FF:FF:FF']) {
        await expectLater(DeviceManagementDataSource(rpc).add(
          sessionId: 'sid', name: 'Device', macAddress: mac, ipAddress: '192.168.1.20',
        ), throwsArgumentError);
      }
      await expectLater(DeviceManagementDataSource(rpc).add(
        sessionId: 'sid', name: 'Device', macAddress: 'AA:BB:CC:DD:EE:FF', ipAddress: '224.0.0.1',
      ), throwsArgumentError);
      expect(rpc.calls, isEmpty);
    });

    test('rejects duplicate reserved MAC and IPv4 addresses', () async {
      final rpc = _Rpc()..getResult = {'values': {
        'cfg001': {'.type': 'host', 'name': 'NAS', 'mac': 'AA:BB:CC:DD:EE:FF', 'ip': '192.168.1.20'},
      }};
      await expectLater(DeviceManagementDataSource(rpc).add(
        sessionId: 'sid', name: 'Laptop', macAddress: 'AA:BB:CC:DD:EE:FF', ipAddress: '192.168.1.21',
      ), throwsArgumentError);
      await expectLater(DeviceManagementDataSource(rpc).add(
        sessionId: 'sid', name: 'Laptop', macAddress: 'AA:BB:CC:DD:EE:01', ipAddress: '192.168.1.20',
      ), throwsArgumentError);
    });


    test('rejects updates that collide with another reservation', () async {
      final rpc = _Rpc()..getResult = {'values': {
        'cfg001': {'.type': 'host', 'name': 'NAS', 'mac': 'AA:BB:CC:DD:EE:FF', 'ip': '192.168.1.20'},
        'cfg002': {'.type': 'host', 'name': 'Printer', 'mac': 'AA:BB:CC:DD:EE:01', 'ip': '192.168.1.21'},
      }};
      await expectLater(DeviceManagementDataSource(rpc).update(
        sessionId: 'sid',
        lease: const StaticDhcpLease(section: 'cfg001', name: 'NAS',
          macAddress: 'AA:BB:CC:DD:EE:FF', ipAddress: '192.168.1.20'),
        name: 'NAS renamed',
        macAddress: 'AA:BB:CC:DD:EE:01',
        ipAddress: '192.168.1.22',
      ), throwsArgumentError);
      expect(rpc.calls.map((call) => call['method']), ['get']);
    });

    test('allows an update to retain its own MAC and IP reservation', () async {
      final rpc = _Rpc()..getResult = {'values': {
        'cfg001': {'.type': 'host', 'name': 'NAS', 'mac': 'AA:BB:CC:DD:EE:FF', 'ip': '192.168.1.20'},
        'cfg002': {'.type': 'host', 'name': 'Printer', 'mac': 'AA:BB:CC:DD:EE:01', 'ip': '192.168.1.21'},
      }};
      await DeviceManagementDataSource(rpc).update(
        sessionId: 'sid',
        lease: const StaticDhcpLease(section: 'cfg001', name: 'NAS',
          macAddress: 'AA:BB:CC:DD:EE:FF', ipAddress: '192.168.1.20'),
        name: 'NAS renamed',
        macAddress: 'aa:bb:cc:dd:ee:ff',
        ipAddress: '192.168.1.20',
      );
      expect(rpc.calls.map((call) => call['method']), [
        'get', 'set', 'commit', 'reload_config',
      ]);
    });

    test('rejects unsafe section names before deleting', () async {
      final rpc = _Rpc();
      await expectLater(
        DeviceManagementDataSource(rpc).remove(
          sessionId: 'sid',
          lease: const StaticDhcpLease(
            section: '../host',
            name: 'NAS',
            macAddress: 'AA:BB:CC:DD:EE:FF',
            ipAddress: '192.168.1.20',
          ),
        ),
        throwsArgumentError,
      );
      expect(rpc.calls, isEmpty);
    });
  });
}

class _Rpc implements RouterRpcClient {
  final calls = <Map<String, dynamic>>[];
  Map<String, dynamic> getResult = const {};
  Map<String, dynamic> addResult = const {};

  @override
  Future<Map<String, dynamic>> call({
    required String sessionId,
    required String object,
    required String method,
    Map<String, dynamic> arguments = const {},
  }) async {
    calls.add({
      'object': object,
      'method': method,
      'arguments': arguments,
    });
    if (method == 'get') return getResult;
    if (method == 'add') return addResult;
    return const {};
  }
}
