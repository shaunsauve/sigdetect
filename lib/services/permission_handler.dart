import 'dart:io';
import 'package:permission_handler/permission_handler.dart';
import '../models/scanned_device.dart';

class ScanPermissionHandler {
  /// Request all permissions needed for the given scan type.
  /// Returns true if all required permissions are granted.
  Future<bool> ensurePermissions(ScanType scanType) async {
    final needed = <Permission>[];

    if (scanType == ScanType.ble || scanType == ScanType.both) {
      needed.add(Permission.bluetoothScan);
      needed.add(Permission.bluetoothConnect);
      // WHY: Android requires location permission to discover BLE devices,
      // even though the app doesn't use location data.
      if (Platform.isAndroid) {
        needed.add(Permission.locationWhenInUse);
      }
    }

    if (scanType == ScanType.wifi || scanType == ScanType.both) {
      if (Platform.isAndroid) {
        needed.add(Permission.locationWhenInUse);
      }
    }

    // Deduplicate (location may be added twice for "both").
    final unique = needed.toSet().toList();
    final statuses = await unique.request();

    return statuses.values.every(
      (s) => s.isGranted || s.isLimited,
    );
  }

  /// Check if any required permission is permanently denied.
  /// If so, the user must go to system settings to grant it.
  Future<bool> anyPermanentlyDenied(ScanType scanType) async {
    if (scanType == ScanType.ble || scanType == ScanType.both) {
      if (await Permission.bluetoothScan.isPermanentlyDenied) return true;
    }
    if (Platform.isAndroid) {
      if (await Permission.locationWhenInUse.isPermanentlyDenied) return true;
    }
    return false;
  }
}
