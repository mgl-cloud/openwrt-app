import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:openwrt_app/core/network/router_rpc_client.dart';
import 'package:openwrt_app/features/routers/data/router_system_transfer_data_source.dart';

void main() {
  group('RouterSystemTransferDataSource', () {
    test('uploads firmware in base64 chunks and validates it', () async {
      final rpc = _Rpc((object, method, args) {
        if (object == 'system' && method == 'validate_firmware_image') {
          return {'valid': true};
        }
        if (object == 'file' && method == 'exec') {
          return {'code': 0, 'stdout': '', 'stderr': ''};
        }
        return const {};
      });
      final result = await RouterSystemTransferDataSource(rpc)
          .uploadAndValidateFirmware(
        'sid',
        Stream<Uint8List>.value(Uint8List.fromList([1, 2, 3])),
      );
      expect(result, contains('validation passed'));
      final write = rpc.calls.first;
      expect(write.object, 'file');
      expect(write.method, 'write');
      expect(write.arguments['path'], '/tmp/firmware.bin');
      expect(write.arguments['data'], 'AQID');
      expect(write.arguments['base64'], isTrue);
      expect(write.arguments['append'], isFalse);
    });

    test('rejects empty firmware before issuing RPC calls', () async {
      final rpc = _Rpc((object, method, args) => const {});
      await expectLater(
        RouterSystemTransferDataSource(rpc).uploadAndValidateFirmware(
          'sid',
          const Stream<Uint8List>.empty(),
        ),
        throwsArgumentError,
      );
      expect(rpc.calls, isEmpty);
    });

    test('uses sysupgrade with -n when configuration should not be kept', () async {
      final rpc = _Rpc((object, method, args) => const {});
      await RouterSystemTransferDataSource(rpc)
          .startFirmwareUpgrade('sid', keepSettings: false);
      expect(rpc.calls.map((call) => call.method), ['upgrade_test', 'upgrade_start']);
      expect(rpc.calls.last.object, 'rpc-sys');
      expect(rpc.calls.last.arguments['keep'], isFalse);
    });

    test('rejects a backup archive without OpenWrt configuration', () async {
      final rpc = _Rpc((object, method, args) {
        if (object == 'file' && method == 'exec') {
          return {'code': 0, 'stdout': 'README.txt\n'};
        }
        return const {};
      });
      await expectLater(
        RouterSystemTransferDataSource(rpc).uploadAndValidateBackup(
          'sid', Stream<Uint8List>.value(Uint8List.fromList([1])),
        ),
        throwsStateError,
      );
    });

    test('rejects backup archives containing path traversal entries', () async {
      final rpc = _Rpc((object, method, args) {
        if (object == 'file' && method == 'exec') {
          return {'code': 0, 'stdout': 'etc/config/network\n../../tmp/payload\n'};
        }
        return const {};
      });
      await expectLater(
        RouterSystemTransferDataSource(rpc).uploadAndValidateBackup(
          'sid', Stream<Uint8List>.value(Uint8List.fromList([1])),
        ),
        throwsStateError,
      );
    });

    test('validates backup archive before returning its listing', () async {
      final rpc = _Rpc((object, method, args) {
        if (object == 'file' && method == 'exec') {
          return {'code': 0, 'stdout': 'etc/config/network\\netc/config/system\\n'};
        }
        return const {};
      });
      final result = await RouterSystemTransferDataSource(rpc)
          .uploadAndValidateBackup(
        'sid',
        Stream<Uint8List>.value(Uint8List.fromList([4, 5, 6])),
      );
      expect(result, contains('etc/config/network'));
      expect(rpc.calls.first.arguments['path'], '/tmp/backup.tar.gz');
    });
  });
}

class _Rpc implements RouterRpcClient {
  _Rpc(this.handler);
  final Map<String, dynamic> Function(
    String object, String method, Map<String, dynamic> arguments,
  ) handler;
  final calls = <({String object, String method, Map<String, dynamic> arguments})>[];

  @override
  Future<Map<String, dynamic>> call({
    required String sessionId,
    required String object,
    required String method,
    Map<String, dynamic> arguments = const {},
  }) async {
    calls.add((object: object, method: method, arguments: arguments));
    return handler(object, method, arguments);
  }
}
