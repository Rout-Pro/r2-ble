package com.gyan.r2ble

import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothManager
import android.content.Context
import android.content.Intent
import android.location.LocationManager
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/// Native scan-environment bridge for the BLE engine.
/// Reports adapter state, Location-services (GPS) toggle and the bonded
/// (paired) device list — earbuds are Classic audio and, once paired,
/// stop BLE advertising, so they only show up here.
class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "r2ble/system")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "environment" -> result.success(environment())
                    "openLocationSettings" -> {
                        startActivity(Intent(Settings.ACTION_LOCATION_SOURCE_SETTINGS))
                        result.success(true)
                    }
                    "openBluetoothSettings" -> {
                        startActivity(Intent(Settings.ACTION_BLUETOOTH_SETTINGS))
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun environment(): Map<String, Any?> {
        val btManager = getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager
        val adapter = btManager?.adapter
        val locationManager =
            getSystemService(Context.LOCATION_SERVICE) as? LocationManager
        val locationOn = try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                locationManager?.isLocationEnabled == true
            } else {
                locationManager?.isProviderEnabled(LocationManager.GPS_PROVIDER) == true ||
                    locationManager?.isProviderEnabled(LocationManager.NETWORK_PROVIDER) == true
            }
        } catch (e: Exception) {
            false
        }

        val bonded = mutableListOf<Map<String, String>>()
        try {
            adapter?.bondedDevices?.forEach { device ->
                val type = when (device.type) {
                    BluetoothDevice.DEVICE_TYPE_CLASSIC -> "classic"
                    BluetoothDevice.DEVICE_TYPE_LE -> "le"
                    BluetoothDevice.DEVICE_TYPE_DUAL -> "dual"
                    else -> "unknown"
                }
                bonded.add(
                    mapOf(
                        "name" to (device.name ?: ""),
                        "address" to device.address,
                        "type" to type,
                    )
                )
            }
        } catch (e: SecurityException) {
            // BLUETOOTH_CONNECT not granted yet — empty list, Dart prompts.
        } catch (e: Exception) {
            // Adapter unavailable etc.
        }

        return mapOf(
            "sdk" to Build.VERSION.SDK_INT,
            "bluetoothOn" to (adapter?.isEnabled == true),
            "locationServicesOn" to locationOn,
            "bondedDevices" to bonded,
        )
    }
}
