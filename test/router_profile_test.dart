import 'package:flutter_test/flutter_test.dart';
import 'package:openwrt_app/features/routers/domain/router_profile.dart';

void main() {
  group('RouterProfile', () {
    test('serializes and restores a saved router profile', () {
      const profile = RouterProfile(
        id: 'router-1',
        name: 'Home',
        url: 'https://192.168.1.1:8443',
        username: 'root',
        password: 'secret',
      );

      final restored = RouterProfile.fromJson(profile.toJson());

      expect(restored.id, profile.id);
      expect(restored.name, profile.name);
      expect(restored.url, profile.url);
      expect(restored.username, profile.username);
      expect(restored.password, profile.password);
    });
  });
}
