// R2 BLE — Widget smoke test
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ble_explorer/main.dart';

void main() {
  testWidgets('R2 BLE boots without crashing', (WidgetTester tester) async {
    await tester.pumpWidget(const BleExplorerRoot(skipOnboarding: true));
    expect(find.byType(MaterialApp), findsOneWidget);
    // Stay on splash: flutter_blue_plus has no test-platform implementation,
    // so entering Home in a widget test throws UnsupportedError.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 5));
  });
}
