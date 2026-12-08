import 'dart:typed_data';

import 'package:dio/dio.dart';

import 'router_rpc_client.dart';
import 'ubus_endpoint_config.dart';
import 'ubus_exception.dart';

/// Low-level JSON-RPC transport. It owns neither credentials nor sessions.
class UbusClient implements RouterRpcClient {
  UbusClient({
    required String routerUrl,
    Dio? dio,
    UbusEndpointConfig endpointConfig = const UbusEndpointConfig(),
    Duration connectTimeout = const Duration(seconds: 8),
    Duration receiveTimeout = const Duration(seconds: 15),
  })  : _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: connectTimeout,
                receiveTimeout: receiveTimeout,
                sendTimeout: receiveTimeout,
                responseType: ResponseType.json,
                headers: const {'Content-Type': 'application/json'},
              ),
            ),
        _endpoint = endpointConfig.resolve(routerUrl);

  final Dio _dio;
  final Uri _endpoint;
  int _requestId = 0;

  /// Closes the underlying HTTP transport when a router session is released.
  Future<void> close() async {
    _dio.close(force: true);
  }

  /// Downloads a LuCI configuration archive using the active ubus session.
  Future<Uint8List> downloadConfigurationBackup(String sessionId) async {
    final uri = _endpoint.replace(
      path: '/cgi-bin/luci/cgi-backup',
      queryParameters: const {},
    );
    late final Response<dynamic> response;
    try {
      response = await _dio.postUri<dynamic>(
        uri,
        data: 'sessionid=${Uri.encodeQueryComponent(sessionId)}',
        options: Options(
          contentType: Headers.formUrlEncodedContentType,
          responseType: ResponseType.bytes,
          receiveTimeout: const Duration(minutes: 1),
        ),
      );
    } on DioException {
      throw const UbusException('Unable to download router configuration backup');
    }
    final data = response.data;
    if (data is! List<int> ||
        data.length < 2 ||
        data[0] != 0x1f ||
        data[1] != 0x8b) {
      throw const UbusException('Router did not return a valid gzip backup archive');
    }
    return Uint8List.fromList(data);
  }

  @override
  Future<Map<String, dynamic>> call({
    required String sessionId,
    required String object,
    required String method,
    Map<String, dynamic> arguments = const {},
  }) async {
    final id = ++_requestId;
    final body = <String, dynamic>{
      'jsonrpc': '2.0',
      'id': id,
      'method': 'call',
      'params': [sessionId, object, method, arguments],
    };

    late final Response<dynamic> response;
    try {
      response = await _dio.postUri<dynamic>(_endpoint, data: body);
    } on DioException catch (error) {
      throw UbusException(
        error.type == DioExceptionType.connectionTimeout ||
                error.type == DioExceptionType.receiveTimeout
            ? 'Connection to router timed out'
            : 'Unable to communicate with router',
      );
    }

    final payload = response.data;
    if (payload is! Map) {
      throw const UbusException('Router returned an invalid JSON-RPC response');
    }
    if (payload['id'] != id) {
      throw const UbusException('Router response ID did not match request');
    }

    final result = payload['result'];
    if (result is! List || result.isEmpty || result.first is! int) {
      throw const UbusException('Router returned an invalid ubus result envelope');
    }

    final status = result.first as int;
    if (status != UbusStatus.ok) {
      throw UbusException(UbusStatus.describe(status), statusCode: status);
    }
    if (result.length < 2 || result[1] is! Map) {
      return <String, dynamic>{};
    }
    return Map<String, dynamic>.from(result[1] as Map);
  }
}
