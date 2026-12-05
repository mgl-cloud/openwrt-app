import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:openwrt_app/app.dart';

void main() {
  testWidgets('app starts and shows the router manager', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: OpenWrtApp()));
    await tester.pump();

    expect(find.text('OpenWrt Manager'), findsOneWidget);
  });
}
