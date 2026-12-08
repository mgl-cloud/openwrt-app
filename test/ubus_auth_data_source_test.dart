import 'package:flutter_test/flutter_test.dart';
import 'package:openwrt_app/core/network/router_rpc_client.dart';
import 'package:openwrt_app/features/authentication/data/ubus_auth_data_source.dart';

void main() {
  group('UbusAuthDataSource', () {
    test('logs in and parses the returned session metadata', () async {
      final rpc = _RecordingRpc({
        'ubus_rpc_session': 'session-123',
        'expires': 600,
        'timeout': 300,
      });
      final auth = UbusAuthDataSource(rpc);

      final session = await auth.login(
        username: 'root',
        password: 'secret',
      );

      expect(session.id, 'session-123');
      expect(session.expiresIn, 600);
      expect(session.timeout, 300);
      expect(rpc.calls.single.object, 'session');
      expect(rpc.calls.single.method, 'login');
      expect(rpc.calls.single.arguments, {
        'username': 'root',
        'password': 'secret',
      });
    });

    test('rejects a login response without a session token', () async {
      final auth = UbusAuthDataSource(_RecordingRpc({}));

      await expectLater(
        auth.login(username: 'root', password: 'secret'),
        throwsA(isA<Exception>()),
      );
    });

    test('destroys the active ubus session on logout', () async {
      final rpc = _RecordingRpc({});
      await UbusAuthDataSource(rpc).logout('session-123');

      expect(rpc.calls.single.sessionId, 'session-123');
      expect(rpc.calls.single.object, 'session');
      expect(rpc.calls.single.method, 'destroy');
    });
  });
}

class _RecordedCall {
  const _RecordedCall({
    required this.sessionId,
    required this.object,
    required this.method,
    required this.arguments,
  });

  final String sessionId;
  final String object;
  final String method;
  final Map<String, dynamic> arguments;
}

class _RecordingRpc implements RouterRpcClient {
  _RecordingRpc(this.response);

  final Map<String, dynamic> response;
  final calls = <_RecordedCall>[];

  @override
  Future<Map<String, dynamic>> call({
    required String sessionId,
    required String object,
    required String method,
    Map<String, dynamic> arguments = const {},
  }) async {
    calls.add(_RecordedCall(
      sessionId: sessionId,
      object: object,
      method: method,
      arguments: arguments,
    ));
    return response;
  }
}
