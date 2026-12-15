import 'dart:convert';
import 'dart:typed_data';

import '../../../core/network/router_rpc_client.dart';
import '../../../core/network/ubus_client.dart';

class RouterSystemTransferDataSource {
  const RouterSystemTransferDataSource(this._rpc);

  final RouterRpcClient _rpc;
  static const _backupPath = '/tmp/backup.tar.gz';
  static const _firmwarePath = '/tmp/firmware.bin';
  static const _chunkSize = 48 * 1024;

  Future<Uint8List> createBackup(String sessionId) async {
    final client = _rpc;
    if (client is! UbusClient) {
      throw StateError('HTTP backup download is not supported by this transport');
    }
    return client.downloadConfigurationBackup(sessionId);
  }

  Future<String> uploadAndValidateBackup(
    String sessionId, Stream<Uint8List> bytes,
  ) async {
    await _upload(sessionId, _backupPath, bytes);
    final result = await _exec(sessionId, '/bin/tar', ['-tzf', _backupPath]);
    final listing = result['stdout']?.toString() ?? '';
    final entries = listing
        .split(RegExp(r'\r?\n'))
        .map((entry) => entry.trim())
        .where((entry) => entry.isNotEmpty)
        .toList(growable: false);
    if (entries.isEmpty) {
      throw StateError('Backup archive contains no files');
    }
    var containsConfiguration = false;
    for (final entry in entries) {
      final normalized = entry.startsWith('./') ? entry.substring(2) : entry;
      final segments = normalized.split('/');
      if (normalized.startsWith('/') ||
          segments.any((segment) => segment == '..') ||
          normalized.contains(String.fromCharCode(0))) {
        throw StateError('Backup archive contains an unsafe path');
      }
      if (normalized == 'etc/config' ||
          normalized.startsWith('etc/config/')) {
        containsConfiguration = true;
      }
    }
    if (!containsConfiguration) {
      throw StateError('Backup archive does not contain OpenWrt configuration');
    }
    return listing;
  }

  Future<void> restoreBackup(String sessionId) async {
    await _exec(sessionId, '/sbin/sysupgrade', ['--restore-backup', _backupPath]);
    await _exec(sessionId, '/sbin/reboot', const []);
  }

  Future<String> uploadAndValidateFirmware(
    String sessionId, Stream<Uint8List> bytes,
  ) async {
    await _upload(sessionId, _firmwarePath, bytes);
    final validation = await _rpc.call(
      sessionId: sessionId, object: 'system',
      method: 'validate_firmware_image',
      arguments: {'path': _firmwarePath},
    );
    if (validation['valid'] != true) {
      throw StateError(validation['message']?.toString() ??
        'Firmware image is not valid for this router');
    }
    final test = await _exec(sessionId, '/sbin/sysupgrade', ['--test', _firmwarePath]);
    final detail = test['stderr']?.toString().trim() ?? '';
    return detail.isEmpty
      ? 'Image validation passed. The router accepts this firmware image.'
      : 'Image validation passed. $detail';
  }

  Future<void> startFirmwareUpgrade(
    String sessionId, {required bool keepSettings}
  ) async {
    try {
      await _rpc.call(
        sessionId: sessionId,
        object: 'rpc-sys',
        method: 'upgrade_test',
      );
    } catch (_) {
      await _exec(sessionId, '/sbin/sysupgrade', [
        if (!keepSettings) '-n',
        _firmwarePath,
      ]);
      return;
    }
    await _rpc.call(
      sessionId: sessionId,
      object: 'rpc-sys',
      method: 'upgrade_start',
      arguments: {'keep': keepSettings},
    );
  }

  Future<void> _upload(
    String sessionId, String path, Stream<Uint8List> stream,
  ) async {
    var append = false;
    var total = 0;
    await for (final input in stream) {
      for (var offset = 0; offset < input.length; offset += _chunkSize) {
        final end = (offset + _chunkSize < input.length)
          ? offset + _chunkSize : input.length;
        final chunk = Uint8List.sublistView(input, offset, end);
        if (chunk.isEmpty) continue;
        await _rpc.call(
          sessionId: sessionId, object: 'file', method: 'write',
          arguments: {
            'path': path,
            'data': base64Encode(chunk),
            'base64': true,
            'append': append,
            'mode': 384,
          },
        );
        append = true;
        total += chunk.length;
      }
    }
    if (total == 0) throw ArgumentError('Selected file is empty');
  }

  Future<Map<String, dynamic>> _exec(
    String sessionId, String command, List<String> params,
  ) async {
    final result = await _rpc.call(
      sessionId: sessionId, object: 'file', method: 'exec',
      arguments: {'command': command, 'params': params},
    );
    final code = _int(result['code']);
    if (code != 0) {
      final stderr = result['stderr']?.toString().trim() ?? '';
      throw StateError(stderr.isEmpty ? '$command failed (exit $code)' : stderr);
    }
    return result;
  }

  int _int(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

}
