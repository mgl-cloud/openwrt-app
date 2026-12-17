import 'package:flutter_test/flutter_test.dart';
import 'package:openwrt_app/core/network/router_rpc_client.dart';
import 'package:openwrt_app/features/wireless/data/wireless_data_source.dart';

void main() {
  group('WirelessDataSource', () {
    test('maps radio and SSID status from ubus payload', () async {
      final rpc = _FakeRpc();
      final radios = await WirelessDataSource(rpc).load('session');

      expect(radios, hasLength(1));
      expect(radios.single.device, 'radio0');
      expect(radios.single.enabled, isTrue);
      expect(radios.single.up, isTrue);
      expect(radios.single.channel, '6');
      expect(radios.single.bandwidth, 'HE20');
      expect(radios.single.band, '5g');
      expect(radios.single.interfaces.single.ssid, 'Home WiFi');
      expect(radios.single.interfaces.single.section, 'default_radio0');
      expect(radios.single.interfaces.single.encryption, 'psk2');
      expect(radios.single.interfaces.single.up, isTrue);
    });

    test('updates SSID, commits wireless config and reloads network', () async {
      final rpc = _FakeRpc();
      await WirelessDataSource(rpc).setSsid(
        sessionId: 'session',
        section: 'default_radio0',
        ssid: 'New Home WiFi',
      );

      expect(rpc.calls, [
        {
          'object': 'uci',
          'method': 'set',
          'arguments': {
            'config': 'wireless',
            'section': 'default_radio0',
            'values': {'ssid': 'New Home WiFi'},
          },
        },
        {
          'object': 'uci',
          'method': 'commit',
          'arguments': {'config': 'wireless'},
        },
        {
          'object': 'network',
          'method': 'reload',
          'arguments': <String, dynamic>{},
        },
      ]);
    });

    test('preserves significant leading and trailing SSID spaces', () async {
      final rpc = _FakeRpc();
      await WirelessDataSource(rpc).setSsid(
        sessionId: 'session', section: 'default_radio0', ssid: ' Home WiFi ',
      );
      expect(rpc.calls.first['arguments']['values']['ssid'], ' Home WiFi ');
    });

    test('rejects invalid SSIDs before making RPC calls', () async {
      final rpc = _FakeRpc();
      expect(
        () => WirelessDataSource(rpc).setSsid(
          sessionId: 'session',
          section: 'default_radio0',
          ssid: ' ',
        ),
        throwsArgumentError,
      );
      expect(rpc.calls, isEmpty);
    });

    test('updates WPA2 security and password in one UCI transaction', () async {
      final rpc = _FakeRpc();
      await WirelessDataSource(rpc).setSecurity(
        sessionId: 'session',
        section: 'default_radio0',
        encryption: 'psk2',
        password: 'correct-horse',
      );

      expect(rpc.calls, [
        {
          'object': 'uci',
          'method': 'set',
          'arguments': {
            'config': 'wireless',
            'section': 'default_radio0',
            'values': {
              'encryption': 'psk2',
              'key': 'correct-horse',
            },
          },
        },
        {
          'object': 'uci',
          'method': 'commit',
          'arguments': {'config': 'wireless'},
        },
        {
          'object': 'network',
          'method': 'reload',
          'arguments': <String, dynamic>{},
        },
      ]);
    });

    test('removes the key when switching to an open network', () async {
      final rpc = _FakeRpc();
      await WirelessDataSource(rpc).setSecurity(
        sessionId: 'session',
        section: 'default_radio0',
        encryption: 'none',
        password: '',
      );
      expect(rpc.calls.first, {
        'object': 'uci',
        'method': 'delete',
        'arguments': {
          'config': 'wireless',
          'section': 'default_radio0',
          'option': 'key',
        },
      });
      expect(rpc.calls[1]['arguments']['values'], {'encryption': 'none'});
      expect(rpc.calls.last['method'], 'reload');
    });

    test('rejects unsafe wireless section names before RPC', () async {
      final rpc = _FakeRpc();
      await expectLater(WirelessDataSource(rpc).setSettings(
        sessionId: 'session', section: '../default_radio0', ssid: 'Home',
        encryption: 'psk2', password: 'strong-passphrase',
      ), throwsArgumentError);
      expect(rpc.calls, isEmpty);
    });

    test('rejects weak or malformed Wi-Fi passwords before RPC', () async {
      final rpc = _FakeRpc();
      for (final password in ['short', 'bad\npassword']) {
        await expectLater(
          WirelessDataSource(rpc).setSecurity(
            sessionId: 'session',
            section: 'default_radio0',
            encryption: 'psk2',
            password: password,
          ),
          throwsArgumentError,
        );
      }
      expect(rpc.calls, isEmpty);
    });

    test('updates SSID and security in one UCI commit and reload', () async {
      final rpc = _FakeRpc();
      await WirelessDataSource(rpc).setSettings(
        sessionId: 'session', section: 'default_radio0', ssid: 'New Network',
        encryption: 'psk2', password: 'strong-passphrase',
      );
      expect(rpc.calls, [
        {'object': 'uci', 'method': 'set', 'arguments': {
          'config': 'wireless', 'section': 'default_radio0',
          'values': {'ssid': 'New Network', 'encryption': 'psk2', 'key': 'strong-passphrase'},
        }},
        {'object': 'uci', 'method': 'commit', 'arguments': {'config': 'wireless'}},
        {'object': 'network', 'method': 'reload', 'arguments': <String, dynamic>{}},
      ]);
    });

    test('rejects invalid SSID and password before RPC', () async {
      final rpc = _FakeRpc();
      await expectLater(WirelessDataSource(rpc).setSettings(
        sessionId: 'session', section: 'default_radio0', ssid: ' ',
        encryption: 'psk2', password: 'strong-passphrase',
      ), throwsArgumentError);
      await expectLater(WirelessDataSource(rpc).setSettings(
        sessionId: 'session', section: 'default_radio0', ssid: 'Home',
        encryption: 'psk2', password: 'weak',
      ), throwsArgumentError);
      expect(rpc.calls, isEmpty);
    });

    test('updates radio band, channel, bandwidth and country in one UCI reload', () async {
      final rpc = _FakeRpc();
      await WirelessDataSource(rpc).setRadioSettings(
        sessionId: 'session', device: 'radio0', channel: '36',
        bandwidth: 'HE80', country: 'jp', band: '5G',
      );
      expect(rpc.calls, [
        {
          'object': 'uci', 'method': 'set',
          'arguments': {
            'config': 'wireless', 'section': 'radio0',
            'values': {'channel': '36', 'htmode': 'HE80', 'country': 'JP', 'band': '5g'},
          },
        },
        {
          'object': 'uci', 'method': 'commit',
          'arguments': {'config': 'wireless'},
        },
        {
          'object': 'network', 'method': 'reload',
          'arguments': <String, dynamic>{},
        },
      ]);
    });

    test('rejects invalid radio settings before making RPC calls', () async {
      final rpc = _FakeRpc();
      final source = WirelessDataSource(rpc);
      for (final input in [('0', 'HE80', 'JP'), ('36', 'HE999', 'JP'), ('36', 'HE80', 'JPN')]) {
        await expectLater(
          source.setRadioSettings(
            sessionId: 'session', device: 'radio0',
            channel: input.$1, bandwidth: input.$2, country: input.$3,
          ),
          throwsArgumentError,
        );
      }
      expect(rpc.calls, isEmpty);
    });

    test('rejects unsupported radio bands before making RPC calls', () async {
      final rpc = _FakeRpc();
      await expectLater(
        WirelessDataSource(rpc).setRadioSettings(
          sessionId: 'session', device: 'radio0', channel: '36',
          bandwidth: 'HE80', band: '7g',
        ),
        throwsArgumentError,
      );
      expect(rpc.calls, isEmpty);
    });

    test('uses up and down methods with the selected radio device', () async {
      final rpc = _FakeRpc();
      final source = WirelessDataSource(rpc);

      await source.setEnabled(
        sessionId: 'session',
        device: 'radio0',
        enabled: false,
      );
      expect(rpc.lastObject, 'network.wireless');
      expect(rpc.lastMethod, 'down');
      expect(rpc.lastArguments, {'device': 'radio0'});

      await source.setEnabled(
        sessionId: 'session',
        device: 'radio0',
        enabled: true,
      );
      expect(rpc.lastMethod, 'up');
      expect(rpc.lastArguments, {'device': 'radio0'});
    });
  });
}

class _FakeRpc implements RouterRpcClient {
  final calls = <Map<String, dynamic>>[];
  String? lastObject;
  String? lastMethod;
  Map<String, dynamic>? lastArguments;

  @override
  Future<Map<String, dynamic>> call({
    required String sessionId,
    required String object,
    required String method,
    Map<String, dynamic> arguments = const {},
  }) async {
    calls.add({'object': object, 'method': method, 'arguments': arguments});
    lastObject = object;
    lastMethod = method;
    lastArguments = arguments;
    if (method != 'status') return const {};
    return {
      'radio0': {
        'up': true,
        'disabled': false,
        'config': {'channel': '6', 'htmode': 'HE20', 'country': 'US', 'band': '5g'},
        'interfaces': [
          {
            'section': 'default_radio0',
            'ifname': 'phy0-ap0',
            'config': {
              'ssid': 'Home WiFi',
              'mode': 'ap',
              'encryption': 'psk2',
              'network': 'lan',
            },
            'status': {'up': true},
          },
        ],
      },
    };
  }
}
