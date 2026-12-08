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
      expect(radios.single.interfaces.single.ssid, 'Home WiFi');
      expect(radios.single.interfaces.single.encryption, 'psk2');
      expect(radios.single.interfaces.single.up, isTrue);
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
    lastObject = object;
    lastMethod = method;
    lastArguments = arguments;
    if (method != 'status') return const {};
    return {
      'radio0': {
        'up': true,
        'disabled': false,
        'config': {'channel': '6', 'htmode': 'HE20', 'country': 'US'},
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
