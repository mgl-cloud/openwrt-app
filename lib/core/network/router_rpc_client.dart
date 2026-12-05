/// Stable application-facing contract for router RPC operations.
///
/// Feature data sources depend on this interface rather than a concrete
/// transport, HTTP client, or endpoint URL.
abstract interface class RouterRpcClient {
  Future<Map<String, dynamic>> call({
    required String sessionId,
    required String object,
    required String method,
    Map<String, dynamic> arguments = const {},
  });
}
