class UbusException implements Exception {
  const UbusException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => 'UbusException: $message'
      '${statusCode == null ? '' : ' (status $statusCode)'}';
}

class UbusStatus {
  static const int ok = 0;
  static const int invalidCommand = 1;
  static const int invalidArgument = 2;
  static const int methodNotFound = 3;
  static const int notFound = 4;
  static const int noData = 5;
  static const int permissionDenied = 6;
  static const int timeout = 7;
  static const int notSupported = 8;

  static String describe(int code) => switch (code) {
        ok => 'Success',
        invalidCommand => 'Invalid command',
        invalidArgument => 'Invalid argument',
        methodNotFound => 'Method not found',
        notFound => 'Object not found',
        noData => 'No data',
        permissionDenied => 'Permission denied by router ACL',
        timeout => 'Router request timed out',
        notSupported => 'Operation is not supported',
        _ => 'Router returned an unknown ubus status',
      };
}
