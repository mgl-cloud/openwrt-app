import 'ubus_exception.dart';

/// Central configuration for the router RPC endpoint.
///
/// If a firmware family exposes RPC at a different path, change the profile's
/// [rpcPath] or introduce a dedicated endpoint profile here. Feature data
/// sources must never assemble URL paths themselves.
class UbusEndpointConfig {
  const UbusEndpointConfig({this.rpcPath = defaultRpcPath});

  static const String defaultRpcPath = '/ubus';

  final String rpcPath;

  Uri resolve(String routerUrl) {
    final baseUri = Uri.parse(routerUrl.trim());
    if (!baseUri.hasScheme || baseUri.host.isEmpty) {
      throw const UbusException('Router URL must include http:// or https://');
    }
    if (baseUri.scheme != 'http' && baseUri.scheme != 'https') {
      throw const UbusException('Only HTTP and HTTPS router URLs are supported');
    }
    if (baseUri.hasQuery || baseUri.hasFragment) {
      throw const UbusException('Router URL must not contain a query or fragment');
    }

    final configuredPath = rpcPath.trim();
    if (configuredPath.isEmpty || !configuredPath.startsWith('/')) {
      throw const UbusException('RPC path must be an absolute URL path');
    }

    final basePath = baseUri.path.replaceFirst(RegExp(r'/+$'), '');
    final normalizedRpcPath =
        configuredPath.replaceFirst(RegExp(r'/+$'), '');
    if (normalizedRpcPath.isEmpty || normalizedRpcPath == '/') {
      throw const UbusException('RPC path must contain a path segment');
    }

    final alreadyIncludesRpcPath = basePath == normalizedRpcPath ||
        basePath.endsWith(normalizedRpcPath);
    final endpointPath =
        alreadyIncludesRpcPath ? basePath : '$basePath$normalizedRpcPath';

    return baseUri.replace(path: endpointPath);
  }
}
