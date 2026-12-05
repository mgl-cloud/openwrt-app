import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openwrt_app/core/network/ubus_client.dart';
import 'package:openwrt_app/core/network/ubus_endpoint_config.dart';
import 'package:openwrt_app/core/network/ubus_exception.dart';

void main() {
  group('UbusClient', () {
    test('resolves the default endpoint without duplicating its path', () async {
      final adapter = _ReplyAdapter((_) => _okResponse(1, {'uptime': 42}));
      final dio = Dio()..httpClientAdapter = adapter;
      final client = UbusClient(
        routerUrl: 'https://router.example/cgi-bin/luci/ubus',
        dio: dio,
      );

      await client.call(sessionId: 'session', object: 'system', method: 'info');

      expect(adapter.lastUri?.path, '/cgi-bin/luci/ubus');
    });

    test('allows a router-specific endpoint path override', () async {
      final adapter = _ReplyAdapter((_) => _okResponse(1, {}));
      final client = UbusClient(
        routerUrl: 'https://router.example',
        endpointConfig: const UbusEndpointConfig(rpcPath: '/api/rpc'),
        dio: Dio()..httpClientAdapter = adapter,
      );

      await client.call(sessionId: 'session', object: 'system', method: 'info');

      expect(adapter.lastUri?.path, '/api/rpc');
    });

    test('sends the JSON-RPC envelope and returns result data', () async {
      final adapter = _ReplyAdapter((_) => _okResponse(1, {'uptime': 42}));
      final client = UbusClient(
        routerUrl: 'http://192.0.2.1',
        dio: Dio()..httpClientAdapter = adapter,
      );

      final result = await client.call(
        sessionId: 'abc',
        object: 'system',
        method: 'info',
        arguments: {'verbose': true},
      );

      expect(result, {'uptime': 42});
      expect(adapter.lastUri?.path, UbusEndpointConfig.defaultRpcPath);
      expect(adapter.lastRequestData, contains('"jsonrpc":"2.0"'));
      expect(adapter.lastRequestData, contains('"abc","system","info"'));
    });

    test('maps permission denied status to UbusException', () async {
      final adapter = _ReplyAdapter((_) => _response({
        'jsonrpc': '2.0',
        'id': 1,
        'result': [UbusStatus.permissionDenied],
      }));
      final client = UbusClient(
        routerUrl: 'http://192.0.2.1',
        dio: Dio()..httpClientAdapter = adapter,
      );

      await expectLater(
        client.call(sessionId: 'abc', object: 'system', method: 'info'),
        throwsA(isA<UbusException>().having(
          (e) => e.statusCode,
          'statusCode',
          UbusStatus.permissionDenied,
        )),
      );
    });

    test('rejects a response with a mismatched request ID', () async {
      final adapter = _ReplyAdapter((_) => _okResponse(999, {}));
      final client = UbusClient(
        routerUrl: 'http://192.0.2.1',
        dio: Dio()..httpClientAdapter = adapter,
      );

      await expectLater(
        client.call(sessionId: 'abc', object: 'system', method: 'info'),
        throwsA(isA<UbusException>().having(
          (e) => e.message,
          'message',
          contains('ID'),
        )),
      );
    });

    test('rejects an invalid response envelope', () async {
      final adapter = _ReplyAdapter((_) => _response({'id': 1, 'result': 'bad'}));
      final client = UbusClient(
        routerUrl: 'http://192.0.2.1',
        dio: Dio()..httpClientAdapter = adapter,
      );

      await expectLater(
        client.call(sessionId: 'abc', object: 'system', method: 'info'),
        throwsA(isA<UbusException>()),
      );
    });

    test('normalizes connection timeouts', () async {
      final adapter = _ReplyAdapter((options) => throw DioException(
            requestOptions: options,
            type: DioExceptionType.connectionTimeout,
          ));
      final client = UbusClient(
        routerUrl: 'http://192.0.2.1',
        dio: Dio()..httpClientAdapter = adapter,
      );

      await expectLater(
        client.call(sessionId: 'abc', object: 'system', method: 'info'),
        throwsA(isA<UbusException>().having(
          (e) => e.message,
          'message',
          contains('timed out'),
        )),
      );
    });
  });
}

ResponseBody _okResponse(int id, Map<String, dynamic> data) =>
    _response({
      'jsonrpc': '2.0',
      'id': id,
      'result': [UbusStatus.ok, data],
    });

ResponseBody _response(Map<String, dynamic> payload) =>
    ResponseBody.fromString(jsonEncode(payload), 200, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });

class _ReplyAdapter implements HttpClientAdapter {
  _ReplyAdapter(this.reply);

  final ResponseBody Function(RequestOptions options) reply;
  Uri? lastUri;
  String? lastRequestData;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    lastUri = options.uri;
    final chunks = <int>[];
    if (requestStream != null) {
      await for (final chunk in requestStream) {
        chunks.addAll(chunk);
      }
    }
    lastRequestData = utf8.decode(chunks);
    return reply(options);
  }

  @override
  void close({bool force = false}) {}
}
