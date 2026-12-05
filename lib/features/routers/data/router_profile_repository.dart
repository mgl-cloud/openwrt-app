import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../domain/router_profile.dart';

class RouterProfileRepository {
  RouterProfileRepository({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  static const _storageKey = 'openwrt.router_profiles.v1';
  final FlutterSecureStorage _storage;

  Future<List<RouterProfile>> loadAll() async {
    final raw = await _storage.read(key: _storageKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map>()
          .map((item) => RouterProfile.fromJson(
                Map<String, dynamic>.from(item),
              ))
          .toList(growable: false);
    } on FormatException {
      return const [];
    } on TypeError {
      return const [];
    }
  }

  Future<void> save(RouterProfile profile) async {
    final profiles = (await loadAll()).toList();
    final index = profiles.indexWhere((item) => item.id == profile.id);
    if (index == -1) {
      profiles.add(profile);
    } else {
      profiles[index] = profile;
    }
    await _storage.write(
      key: _storageKey,
      value: jsonEncode(profiles.map((item) => item.toJson()).toList()),
    );
  }

  Future<void> delete(String id) async {
    final profiles = (await loadAll()).where((item) => item.id != id).toList();
    await _storage.write(
      key: _storageKey,
      value: jsonEncode(profiles.map((item) => item.toJson()).toList()),
    );
  }
}
