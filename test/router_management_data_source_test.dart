import 'package:flutter_test/flutter_test.dart';
import 'package:openwrt_app/core/network/router_rpc_client.dart';
import 'package:openwrt_app/features/routers/data/router_management_data_source.dart';

void main() {
  group('RouterManagementDataSource', () {
    test('maps UCI sections and filters by section type', () async {
      final rpc = _Rpc((method, args) => {
        'values': {
          'cfg1': {'.type': 'rule', 'name': 'Allow DNS', 'proto': 'tcp udp'},
          'cfg2': {'.type': 'redirect', 'name': 'Web', 'src_dport': '8080'},
        },
      });
      final result = await RouterManagementDataSource(rpc)
          .loadSections('sid', 'firewall', types: {'rule'});
      expect(result, hasLength(1));
      expect(result.single.name, 'cfg1');
      expect(result.single.options['name'], 'Allow DNS');
    });

    test('rejects unsafe UCI package before RPC', () async {
      final rpc = _Rpc((method, args) => const {});
      await expectLater(
        RouterManagementDataSource(rpc).loadSections('sid', '../firewall'),
        throwsArgumentError,
      );
      expect(rpc.calls, isEmpty);
    });

    test('validates static interface and saves then commits and reloads', () async {
      final rpc = _Rpc((method, args) {
        if (method == 'get') {
          return {'values': {
            'lan': {'.type': 'interface', 'proto': 'dhcp'},
          }};
        }
        return const {};
      });
      await RouterManagementDataSource(rpc).updateNetworkInterface(
        sessionId: 'sid', section: 'lan', protocol: 'static',
        ipAddress: '192.168.1.1', netmask: '255.255.255.0',
        gateway: '192.168.1.254', dns: ['1.1.1.1', '2606:4700:4700::1111'],
      );
      expect(rpc.calls.map((c) => c.method),
        ['get', 'delete', 'set', 'commit', 'reload_config']);
    });

    test('rejects malformed IP before making an RPC call', () async {
      final rpc = _Rpc((method, args) => const {});
      await expectLater(
        RouterManagementDataSource(rpc).updateNetworkInterface(
          sessionId: 'sid', section: 'lan', protocol: 'static',
          ipAddress: '999.1.1.1', netmask: '255.255.255.0',
        ),
        throwsArgumentError,
      );
      expect(rpc.calls, isEmpty);
    });

    test('rejects non-contiguous IPv4 netmasks before making an RPC call', () async {
      final rpc = _Rpc((method, args) => const {});
      await expectLater(
        RouterManagementDataSource(rpc).updateNetworkInterface(
          sessionId: 'sid',
          section: 'lan',
          protocol: 'static',
          ipAddress: '192.168.1.1',
          netmask: '255.0.255.0',
        ),
        throwsArgumentError,
      );
      expect(rpc.calls, isEmpty);
    });

    test('rejects malformed IPv6 DNS addresses before making an RPC call', () async {
      final rpc = _Rpc((method, args) => const {});
      await expectLater(
        RouterManagementDataSource(rpc).updateNetworkInterface(
          sessionId: 'sid',
          section: 'lan',
          protocol: 'static',
          ipAddress: '192.168.1.1',
          netmask: '255.255.255.0',
          dns: ['::::'],
        ),
        throwsArgumentError,
      );
      expect(rpc.calls, isEmpty);
    });

    test('rejects invalid firewall ports before making an RPC call', () async {
      final rpc = _Rpc((method, args) => const {});
      await expectLater(
        RouterManagementDataSource(rpc).addSection(
          sessionId: 'sid',
          config: 'firewall',
          type: 'rule',
          values: {
            'name': 'Bad port',
            'src': 'wan',
            'proto': 'tcp',
            'dest_port': '70000',
            'target': 'ACCEPT',
          },
        ),
        throwsArgumentError,
      );
      expect(rpc.calls, isEmpty);
    });

    test('saves PPPoE credentials and custom DNS', () async {
      final rpc = _Rpc((method, args) {
        if (method == 'get') {
          return {'values': {
            'wan': {
              '.type': 'interface',
              'proto': 'static',
              'ipaddr': '192.0.2.2',
              'netmask': '255.255.255.0',
              'gateway': '192.0.2.1',
            },
          }};
        }
        return const {};
      });
      await RouterManagementDataSource(rpc).updateNetworkInterface(
        sessionId: 'sid',
        section: 'wan',
        protocol: 'pppoe',
        pppoeUsername: 'user@example',
        pppoePassword: 'secret',
        dns: ['1.1.1.1', '2606:4700:4700::1111'],
      );
      final setCall = rpc.calls.firstWhere((call) => call.method == 'set');
      final values = setCall.args['values'] as Map;
      expect(values['proto'], 'pppoe');
      expect(values['username'], 'user@example');
      expect(values['password'], 'secret');
      expect(values['peerdns'], '0');
      expect(values['dns'], ['1.1.1.1', '2606:4700:4700::1111']);
      expect(rpc.calls.map((call) => call.method), [
        'get', 'delete', 'delete', 'delete', 'delete', 'set', 'commit', 'reload_config',
      ]);
      expect(
        rpc.calls.where((call) => call.method == 'delete')
            .map((call) => call.args['option']).toSet(),
        {'proto', 'ipaddr', 'netmask', 'gateway'},
      );
    });

    test('validates existing port forward options before updating', () async {
      final rpc = _Rpc((method, args) => const {});
      await RouterManagementDataSource(rpc).saveSection(
        sessionId: 'sid',
        config: 'firewall',
        section: 'cfg123',
        values: {
          'name': 'Web',
          'src': 'wan',
          'dest': 'lan',
          'proto': 'tcp',
          'target': 'DNAT',
          'src_dport': '443',
          'dest_ip': '192.168.1.10',
          'dest_port': '443',
        },
        reloadFirewall: true,
      );
      expect(rpc.calls.map((call) => call.method), ['set', 'commit', 'reload_config']);
    });

    test('updates firewall enabled state without replacing other UCI options', () async {
      final rpc = _Rpc((method, args) => const {});
      await RouterManagementDataSource(rpc).saveSection(
        sessionId: 'sid',
        config: 'firewall',
        section: 'cfg01',
        values: {'enabled': '0'},
        reloadFirewall: true,
      );
      expect(rpc.calls.map((call) => call.method), ['set', 'commit', 'reload_config']);
      expect(rpc.calls.first.args['values'], {'enabled': '0'});
    });

    test('rejects invalid firewall enabled values before RPC', () async {
      final rpc = _Rpc((method, args) => const {});
      await expectLater(
        RouterManagementDataSource(rpc).saveSection(
          sessionId: 'sid',
          config: 'firewall',
          section: 'cfg01',
          values: {'enabled': 'yes'},
        ),
        throwsArgumentError,
      );
      expect(rpc.calls, isEmpty);
    });

    test('updates DHCP pool and lease settings in one commit and reload', () async {
      final rpc = _Rpc((method, args) {
        if (method == 'get') {
          return {'values': {'lan': {'.type': 'dhcp', 'interface': 'lan'}}};
        }
        return const {};
      });
      await RouterManagementDataSource(rpc).updateDhcpServer(
        sessionId: 'sid', section: 'lan', start: '80', limit: '120',
        leaseTime: '1d', enabled: false,
      );
      expect(rpc.calls.map((call) => call.method), ['get', 'set', 'commit', 'reload_config']);
      expect(rpc.calls[1].args['values'], {
        'start': '80', 'limit': '120', 'leasetime': '1d', 'ignore': '1',
      });
    });

    test('rejects invalid DHCP pool and lease values before RPC', () async {
      final rpc = _Rpc((method, args) => const {});
      await expectLater(
        RouterManagementDataSource(rpc).updateDhcpServer(
          sessionId: 'sid', section: 'lan', start: '0', limit: '120',
          leaseTime: '12h', enabled: true,
        ),
        throwsArgumentError,
      );
      await expectLater(
        RouterManagementDataSource(rpc).updateDhcpServer(
          sessionId: 'sid', section: 'lan', start: '10', limit: '100',
          leaseTime: '12 hours', enabled: true,
        ),
        throwsArgumentError,
      );
      expect(rpc.calls, isEmpty);
    });

    test('updates hostname, timezone and existing NTP servers in one commit', () async {
      final rpc = _Rpc((method, args) {
        if (method == 'get') {
          return {
            'values': {
              'ntp': {'.type': 'timeserver', 'server': ['0.openwrt.pool.ntp.org']},
            },
          };
        }
        return const {};
      });
      await RouterManagementDataSource(rpc).updateSystemSettings(
        sessionId: 'sid',
        section: 'cfg01',
        hostname: 'home-router',
        timezone: 'JST-9',
        zonename: 'Asia/Tokyo',
        ntpServers: ['ntp1.example.net', '1.1.1.1'],
      );

      expect(rpc.calls.map((call) => call.method),
        ['get', 'set', 'set', 'commit', 'reload_config']);
      expect(rpc.calls[1].args['values'], {
        'hostname': 'home-router',
        'timezone': 'JST-9',
        'zonename': 'Asia/Tokyo',
      });
      expect(rpc.calls[2].args['values'], {
        'server': ['ntp1.example.net', '1.1.1.1'],
      });
    });

    test('creates NTP section and rejects unsafe server values', () async {
      final rpc = _Rpc((method, args) {
        if (method == 'get') return {'values': <String, dynamic>{}};
        if (method == 'add') return {'section': 'cfg_ntp'};
        return const {};
      });
      await RouterManagementDataSource(rpc).updateSystemSettings(
        sessionId: 'sid',
        section: 'cfg01',
        hostname: 'home-router',
        timezone: 'UTC0',
        zonename: 'Etc/UTC',
        ntpServers: ['time.example.net'],
      );
      expect(rpc.calls.map((call) => call.method),
        ['get', 'set', 'add', 'set', 'commit', 'reload_config']);

      final invalidRpc = _Rpc((method, args) => const {});
      await expectLater(
        RouterManagementDataSource(invalidRpc).updateSystemSettings(
          sessionId: 'sid',
          section: 'cfg01',
          hostname: 'home-router',
          timezone: 'UTC0',
          zonename: 'Etc/UTC',
          ntpServers: ['bad server; reboot'],
        ),
        throwsArgumentError,
      );
      expect(invalidRpc.calls, isEmpty);
    });

    test('restores committed network options when apply reload fails', () async {
      var reloadCount = 0;
      final rpc = _Rpc((method, args) {
        if (method == 'get') {
          return {'values': {
            'lan': {
              '.type': 'interface',
              'proto': 'static',
              'ipaddr': '192.168.1.1',
              'netmask': '255.255.255.0',
              'gateway': '192.168.1.254',
            },
          }};
        }
        if (method == 'reload_config' && reloadCount++ == 0) {
          throw StateError('network reload failed');
        }
        return const {};
      });
      await expectLater(
        RouterManagementDataSource(rpc).updateNetworkInterface(
          sessionId: 'sid',
          section: 'lan',
          protocol: 'dhcp',
        ),
        throwsStateError,
      );
      final setCalls = rpc.calls.where((call) => call.method == 'set').toList();
      expect(setCalls, hasLength(2));
      expect(setCalls.last.args['values'], {
        'proto': 'static',
        'ipaddr': '192.168.1.1',
        'netmask': '255.255.255.0',
        'gateway': '192.168.1.254',
      });
      expect(rpc.calls.where((call) => call.method == 'commit'), hasLength(2));
      expect(rpc.calls.where((call) => call.method == 'reload_config'), hasLength(2));
    });

    test('reads per-interface byte counters', () async {
      final rpc = _Rpc((method, args) => {
        'interface': [
          {'interface': 'wan', 'statistics': {
            'rx_bytes': 1200, 'tx_bytes': 3400,
            'rx_packets': 12, 'tx_packets': 34,
          }},
        ],
      });
      final result = await RouterManagementDataSource(rpc).loadTraffic('sid');
      expect(result.single.name, 'wan');
      expect(result.single.rxBytes, 1200);
      expect(result.single.txBytes, 3400);
    });
  });
}

class _Rpc implements RouterRpcClient {
  _Rpc(this.handler);
  final Map<String, dynamic> Function(String, Map<String, dynamic>) handler;
  final calls = <({String method, Map<String, dynamic> args})>[];

  @override
  Future<Map<String, dynamic>> call({
    required String sessionId,
    required String object,
    required String method,
    Map<String, dynamic> arguments = const {},
  }) async {
    calls.add((method: method, args: arguments));
    return handler(method, arguments);
  }
}

