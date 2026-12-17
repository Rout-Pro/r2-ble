import 'dart:io';

import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

/// Heavy scan-engine helpers: environment checks, blocker classification,
/// bonded (paired) devices and friendly errors.
///
/// Why this exists (v1.0.0 bug: "earbuds on, scan, no device found"):
/// 1. BLUETOOTH_SCAN used `neverForLocation` and location permission was
///    capped at API 30. On many OEMs (vivo/Funtouch included) Android then
///    silently returns ZERO scan results, and location-bearing adverts are
///    stripped. Fixed in the manifest + runtime requests.
/// 2. Location *services* (GPS toggle) off also yields empty scans on many
///    phones even with permissions granted.
/// 3. Earbuds/headphones are usually Bluetooth Classic audio devices. Once
///    paired/connected they stop BLE advertising, so a BLE scan legitimately
///    cannot see them — they must be shown from the bonded list instead.
class BleScanEngine {
  BleScanEngine._();

  static const MethodChannel _channel = MethodChannel('r2ble/system');

  /// Snapshot of everything that can silently break a scan.
  static Future<ScanEnvironment> environment() async {
    var sdk = 31;
    var bluetoothOn = false;
    var locationServicesOn = true;
    var bonded = <BondedDevice>[];
    if (Platform.isAndroid) {
      try {
        final raw =
            await _channel.invokeMapMethod<String, dynamic>('environment');
        if (raw != null) {
          sdk = (raw['sdk'] as num?)?.toInt() ?? sdk;
          bluetoothOn = raw['bluetoothOn'] == true;
          locationServicesOn = raw['locationServicesOn'] == true;
          final list = raw['bondedDevices'];
          if (list is List) {
            bonded = list
                .whereType<Map>()
                .map((m) => BondedDevice(
                      name: (m['name'] ?? '').toString(),
                      address: (m['address'] ?? '').toString(),
                      type: (m['type'] ?? 'unknown').toString(),
                    ))
                .where((d) => d.address.isNotEmpty)
                .toList();
          }
        }
      } catch (_) {
        // Channel unavailable (tests/iOS): fall through with defaults.
      }
    }
    Future<bool> granted(Permission p) async {
      if (!Platform.isAndroid) return true;
      final s = await p.status;
      return s == PermissionStatus.granted || s == PermissionStatus.limited;
    }

    return ScanEnvironment(
      sdk: sdk,
      bluetoothOn: bluetoothOn,
      locationServicesOn: locationServicesOn,
      scanPermission: await granted(Permission.bluetoothScan),
      connectPermission: await granted(Permission.bluetoothConnect),
      locationPermission: await granted(Permission.locationWhenInUse),
      bondedDevices: bonded,
    );
  }

  static Future<void> openLocationSettings() async {
    try {
      await _channel.invokeMethod('openLocationSettings');
    } catch (_) {}
  }

  static Future<void> openBluetoothSettings() async {
    try {
      await _channel.invokeMethod('openBluetoothSettings');
    } catch (_) {}
  }
}

class BondedDevice {
  final String name;
  final String address;

  /// classic | le | dual | unknown (Android BluetoothDevice.getType()).
  final String type;
  const BondedDevice(
      {required this.name, required this.address, required this.type});

  String get displayName => name.isNotEmpty ? name : 'Paired device';
  bool get isClassicAudio => type == 'classic';
  String get typeLabel => switch (type) {
        'classic' => 'Classic Bluetooth (audio)',
        'le' => 'Bluetooth LE',
        'dual' => 'Dual mode (Classic + LE)',
        _ => 'Paired',
      };
}

class ScanEnvironment {
  final int sdk;
  final bool bluetoothOn;
  final bool locationServicesOn;
  final bool scanPermission;
  final bool connectPermission;
  final bool locationPermission;
  final List<BondedDevice> bondedDevices;

  const ScanEnvironment({
    required this.sdk,
    required this.bluetoothOn,
    required this.locationServicesOn,
    required this.scanPermission,
    required this.connectPermission,
    required this.locationPermission,
    required this.bondedDevices,
  });

  List<ScanBlocker> get blockers => classifyBlockers(
        sdk: sdk,
        bluetoothOn: bluetoothOn,
        locationServicesOn: locationServicesOn,
        scanPermission: scanPermission,
        connectPermission: connectPermission,
        locationPermission: locationPermission,
      );

  bool get canScan => blockers.isEmpty;
}

enum ScanBlocker {
  bluetoothOff,
  scanPermission,
  connectPermission,
  locationPermission,
  locationServicesOff,
}

extension ScanBlockerText on ScanBlocker {
  String get title => switch (this) {
        ScanBlocker.bluetoothOff => 'Bluetooth is OFF',
        ScanBlocker.scanPermission => 'Nearby devices permission missing',
        ScanBlocker.connectPermission => 'Bluetooth connect permission missing',
        ScanBlocker.locationPermission => 'Location permission missing',
        ScanBlocker.locationServicesOff => 'Location (GPS) is OFF',
      };

  String get detail => switch (this) {
        ScanBlocker.bluetoothOff =>
          'Turn Bluetooth on, then scan again.',
        ScanBlocker.scanPermission =>
          'Android blocks BLE scanning without the Nearby devices permission.',
        ScanBlocker.connectPermission =>
          'Needed to read paired devices and connect.',
        ScanBlocker.locationPermission =>
          'Many phones return an empty scan without Location permission, '
              'even on Android 12+. Your location is never stored.',
        ScanBlocker.locationServicesOff =>
          'Many phones (vivo included) return zero BLE results while the '
              'Location/GPS toggle is off. Turn it on, then scan again.',
      };

  String get fixLabel => switch (this) {
        ScanBlocker.bluetoothOff => 'Turn on Bluetooth',
        ScanBlocker.locationServicesOff => 'Open Location settings',
        _ => 'Grant permission',
      };
}

/// Pure blocker logic — unit tested.
List<ScanBlocker> classifyBlockers({
  required int sdk,
  required bool bluetoothOn,
  required bool locationServicesOn,
  required bool scanPermission,
  required bool connectPermission,
  required bool locationPermission,
}) {
  final out = <ScanBlocker>[];
  if (!bluetoothOn) out.add(ScanBlocker.bluetoothOff);
  if (sdk >= 31) {
    if (!scanPermission) out.add(ScanBlocker.scanPermission);
    if (!connectPermission) out.add(ScanBlocker.connectPermission);
  }
  // Location permission + services matter on every Android version in
  // practice: <=11 by OS rule, 12+ on OEMs that gate scan results.
  if (!locationPermission) out.add(ScanBlocker.locationPermission);
  if (!locationServicesOn) out.add(ScanBlocker.locationServicesOff);
  return out;
}

/// Pure friendly-error mapping — unit tested.
String friendlyScanError(Object e) {
  final s = e.toString().toLowerCase();
  if (s.contains('location services') || s.contains('locationservices')) {
    return 'Location (GPS) is off — Android hides BLE scan results. '
        'Turn Location on and scan again.';
  }
  if (s.contains('permission') || s.contains('securityexception')) {
    return 'Permission missing — grant Nearby devices + Location, '
        'then scan again.';
  }
  if (s.contains('already started') || s.contains('scan_failed_already')) {
    return 'Scan was already running — stopped and restarted.';
  }
  if (s.contains('too frequently') ||
      s.contains('scan_failed_application_registration') ||
      s.contains('registration failed')) {
    return 'Android scan limit hit (5 scans / 30s). Wait a few seconds, '
        'then scan again.';
  }
  if (s.contains('bluetooth is off') || s.contains('adapter')) {
    return 'Bluetooth is off — turn it on and scan again.';
  }
  return 'Scan error: $e';
}

/// Guidance shown when a scan finishes empty. Pure — unit tested.
String emptyScanGuidance({required int bondedCount}) {
  final base = 'No BLE devices advertising nearby.\n'
      'Earbuds/headphones are usually Classic Bluetooth audio: once paired '
      'or connected they stop advertising, so they will not appear here. '
      'Put them in pairing mode (case open / hold button) and scan again, '
      'or disconnect them from phone Bluetooth first.';
  if (bondedCount > 0) {
    return '$base\nYour $bondedCount paired device(s) are listed below.';
  }
  return base;
}
