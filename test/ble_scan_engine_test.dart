import 'package:flutter_test/flutter_test.dart';
import 'package:ble_explorer/services/ble_scan_engine.dart';

void main() {
  group('classifyBlockers', () {
    test('all good on Android 14 -> no blockers', () {
      expect(
        classifyBlockers(
          sdk: 34,
          bluetoothOn: true,
          locationServicesOn: true,
          scanPermission: true,
          connectPermission: true,
          locationPermission: true,
        ),
        isEmpty,
      );
    });

    test('vivo case: BT on but GPS off + no location perm -> both blockers',
        () {
      final b = classifyBlockers(
        sdk: 34,
        bluetoothOn: true,
        locationServicesOn: false,
        scanPermission: true,
        connectPermission: true,
        locationPermission: false,
      );
      expect(b, contains(ScanBlocker.locationPermission));
      expect(b, contains(ScanBlocker.locationServicesOff));
    });

    test('bluetooth off is first blocker', () {
      final b = classifyBlockers(
        sdk: 34,
        bluetoothOn: false,
        locationServicesOn: true,
        scanPermission: false,
        connectPermission: false,
        locationPermission: false,
      );
      expect(b.first, ScanBlocker.bluetoothOff);
      expect(b.length, 4);
    });

    test('old Android needs location, not scan/connect perms', () {
      final b = classifyBlockers(
        sdk: 30,
        bluetoothOn: true,
        locationServicesOn: true,
        scanPermission: false,
        connectPermission: false,
        locationPermission: true,
      );
      expect(b, isEmpty);
    });
  });

  group('friendlyScanError', () {
    test('location services error', () {
      expect(friendlyScanError('Location services are disabled'),
          contains('GPS'));
    });
    test('scan too frequent', () {
      expect(friendlyScanError('SCAN_FAILED_APPLICATION_REGISTRATION_FAILED'),
          contains('scan limit'));
    });
    test('permission error', () {
      expect(friendlyScanError('SecurityException: permission denied'),
          contains('Permission'));
    });
  });

  group('emptyScanGuidance', () {
    test('mentions pairing mode and bonded list', () {
      final g = emptyScanGuidance(bondedCount: 2);
      expect(g, contains('pairing mode'));
      expect(g, contains('2 paired'));
    });
  });

  group('BondedDevice', () {
    test('classic audio label', () {
      const d = BondedDevice(name: 'Buds', address: 'AA:BB', type: 'classic');
      expect(d.isClassicAudio, isTrue);
      expect(d.typeLabel, contains('Classic'));
      expect(d.displayName, 'Buds');
    });
  });
}
