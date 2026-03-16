import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import '../models/scanned_device.dart';

class BleDebugSample {
  final String id;
  final String advName;
  final String platformName;
  final int rssi;

  const BleDebugSample({
    required this.id,
    required this.advName,
    required this.platformName,
    required this.rssi,
  });
}

class BleDebugEvent {
  final DateTime timestamp;
  final int rawCount;
  final int namedCount;
  final int unnamedCount;
  final List<BleDebugSample> samples;

  const BleDebugEvent({
    required this.timestamp,
    required this.rawCount,
    required this.namedCount,
    required this.unnamedCount,
    required this.samples,
  });
}

class BleScanner {
  StreamSubscription<List<ScanResult>>? _subscription;
  final _controller = StreamController<List<ScannedDevice>>.broadcast();
  final _debugController = StreamController<BleDebugEvent>.broadcast();

  // Persistent cache across scan restarts to support grace period
  final Map<String, ScannedDevice> _deviceCache = {};
  final Map<String, DateTime> _lastSeen = {};
  Timer? _cleanupTimer;
  int _currentGracePeriodSeconds = 1;

  DateTime? lastHardwareEventAt;

  Stream<List<ScannedDevice>> get results => _controller.stream;
  Stream<BleDebugEvent> get debugEvents => _debugController.stream;
  Stream<BluetoothAdapterState> get adapterState => FlutterBluePlus.adapterState;

  /// Updates the grace period immediately if a scan is active.
  void setGracePeriod(int seconds) {
    _currentGracePeriodSeconds = seconds;
    debugPrint('BLE: Grace period updated to ${seconds}s');
  }

  Future<void> startScan({int gracePeriodSeconds = 1}) async {
    _currentGracePeriodSeconds = gracePeriodSeconds;
    debugPrint('BLE: startScan (15s cycle, grace=$_currentGracePeriodSeconds) called');
    
    // Periodically prune devices not seen within grace period
    _cleanupTimer?.cancel();
    _cleanupTimer = Timer.periodic(const Duration(milliseconds: 500), (_) {
      _pruneStaleDevices(_currentGracePeriodSeconds);
    });

    try {
      _subscription?.cancel();
      _subscription = FlutterBluePlus.onScanResults.listen((results) {
        lastHardwareEventAt = DateTime.now();
        
        for (final r in results) {
          final id = r.device.remoteId.str;
          final name = r.advertisementData.advName.isEmpty
              ? (r.device.platformName.isEmpty ? '[unnamed]' : r.device.platformName)
              : r.advertisementData.advName;

          _lastSeen[id] = lastHardwareEventAt!;
          _deviceCache[id] = ScannedDevice(
            name: name,
            id: id,
            rssi: r.rssi,
            source: DeviceSource.ble,
          );
        }

        _emitCachedResults();
      });

      await FlutterBluePlus.startScan(
        timeout: const Duration(seconds: 15),
        continuousUpdates: true,
        androidScanMode: AndroidScanMode.lowLatency,
      );
    } catch (e) {
      debugPrint('BLE: Scan Error: $e');
    }
  }

  void _pruneStaleDevices(int graceSeconds) {
    final now = DateTime.now();
    bool changed = false;
    
    _lastSeen.removeWhere((id, lastSeenAt) {
      if (now.difference(lastSeenAt).inSeconds > graceSeconds) {
        _deviceCache.remove(id);
        changed = true;
        return true;
      }
      return false;
    });

    if (changed) {
      _emitCachedResults();
    }
  }

  void _emitCachedResults() {
    final allDevices = _deviceCache.values.toList();
    allDevices.sort((a, b) => b.rssi.compareTo(a.rssi));

    _controller.add(allDevices);

    if (lastHardwareEventAt != null) {
      _debugController.add(BleDebugEvent(
        timestamp: lastHardwareEventAt!,
        rawCount: _deviceCache.length,
        namedCount: allDevices.where((d) => d.name != '[unnamed]').length,
        unnamedCount: allDevices.where((d) => d.name == '[unnamed]').length,
        samples: [],
      ));
    }
  }

  Future<void> stopScan() async {
    _cleanupTimer?.cancel();
    _cleanupTimer = null;
    await FlutterBluePlus.stopScan();
    await _subscription?.cancel();
    _subscription = null;
    lastHardwareEventAt = null;
    _deviceCache.clear();
    _lastSeen.clear();
  }

  void dispose() {
    stopScan();
    _debugController.close();
    _controller.close();
  }
}
