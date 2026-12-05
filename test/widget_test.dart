import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:openwrt_app/app.dart';

void main() {
  testWidgets('app starts and shows the router onboarding screen', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: OpenWrtApp()));

    expect(find.text('OpenWrt'), findsOneWidget);
    expect(find.text('Connect your first router'), findsOneWidget);
    expect(find.text('Add router'), findsOneWidget);
  });
}
