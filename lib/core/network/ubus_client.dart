import 'package:dio/dio.dart';

import 'ubus_exception.dart';

/// Low-level transport for the LuCI ubus JSON-RPC endpoint.
///
/// The client deliberately does not own credentials or session lifecycle.
class UbusClient {
  UbusClient({
    required String routerUrl,
    Dio? dio,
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
        _endpoint = _buildEndpoint(routerUrl);

  final Dio _dio;
  final String _endpoint;
  int _requestId = 0;

  static String _buildEndpoint(String routerUrl) {
    final uri = Uri.parse(routerUrl.trim());
    if (!uri.hasScheme || uri.host.isEmpty) {
      throw const UbusException('Router URL must include http:// or https://');
    }
    if (uri.scheme != 'http' && uri.scheme != 'https') {
      throw const UbusException('Only HTTP and HTTPS router URLs are supported');
    }
    final basePath = uri.path.replaceFirst(RegExp(r'/+
  }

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
      response = await _dio.post<dynamic>(_endpoint, data: body);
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
), '');
    final endpointPath = basePath.endsWith('/ubus') ? basePath : '$basePath/ubus';
    return uri.replace(path: endpointPath, query: null, fragment: null).toString();
  }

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
      response = await _dio.post<dynamic>(_endpoint, data: body);
    } on DioException catch (_) {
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
