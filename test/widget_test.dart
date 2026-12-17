// R2 BLE — Widget smoke test
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ble_explorer/main.dart';

void main() {
  testWidgets('R2 BLE boots without crashing', (WidgetTester tester) async {
    await tester.pumpWidget(const BleExplorerRoot(skipOnboarding: true));
    expect(find.byType(MaterialApp), findsOneWidget);
    // Advance past splash/entry animations, then dispose the tree so
    // no animation/scan timers are left pending.
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 35));
  });
}
