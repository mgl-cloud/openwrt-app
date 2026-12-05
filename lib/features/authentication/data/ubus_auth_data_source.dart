import '../../../core/network/router_rpc_client.dart';
import '../../../core/network/ubus_exception.dart';

class UbusSession {
  const UbusSession({
    required this.id,
    required this.expiresIn,
    required this.timeout,
  });

  final String id;
  final int expiresIn;
  final int timeout;
}

class UbusAuthDataSource {
  const UbusAuthDataSource(this._client);

  final RouterRpcClient _client;

  Future<UbusSession> login({
    required String username,
    required String password,
  }) async {
    final result = await _client.call(
      sessionId: '00000000000000000000000000000000',
      object: 'session',
      method: 'login',
      arguments: {
        'username': username,
        'password': password,
      },
    );

    final sessionId = result['ubus_rpc_session'];
    if (sessionId is! String || sessionId.isEmpty) {
      throw const UbusException('Router login response did not include a session');
    }

    return UbusSession(
      id: sessionId,
      expiresIn: _asInt(result['expires'], fallback: 300),
      timeout: _asInt(result['timeout'], fallback: 300),
    );
  }

  Future<void> logout(String sessionId) async {
    await _client.call(
      sessionId: sessionId,
      object: 'session',
      method: 'destroy',
    );
  }

  int _asInt(dynamic value, {required int fallback}) =>
      value is int ? value : int.tryParse('$value') ?? fallback;
}
