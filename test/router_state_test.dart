import 'package:flutter_test/flutter_test.dart';
import 'package:openwrt_app/features/routers/application/router_controller.dart';

void main() {
  group('RouterState', () {
    test('defaults to disconnected and loading', () {
      const state = RouterState();

      expect(state.isConnected, isFalse);
      expect(state.loading, isTrue);
      expect(state.busy, isFalse);
      expect(state.selectedTab, 0);
      expect(state.profiles, isEmpty);
    });

    test('copyWith preserves values and updates selected tab', () {
      const state = RouterState(
        connectedName: 'Home',
        loading: false,
        busy: true,
        selectedTab: 1,
        error: 'temporary',
      );

      final updated = state.copyWith(selectedTab: 3);

      expect(updated.connectedName, 'Home');
      expect(updated.loading, isFalse);
      expect(updated.busy, isTrue);
      expect(updated.selectedTab, 3);
      expect(updated.error, 'temporary');
    });

    test('explicit clear flags remove nullable state', () {
      const state = RouterState(
        connectedName: 'Home',
        loading: false,
        error: 'offline',
      );

      final updated = state.copyWith(
        clearConnectedName: true,
        clearError: true,
        clearOverview: true,
      );

      expect(updated.connectedName, isNull);
      expect(updated.error, isNull);
      expect(updated.overview, isNull);
      expect(updated.isConnected, isFalse);
    });
  });
}
