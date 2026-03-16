import 'dart:async';
import 'dart:io';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:wifi_scan/wifi_scan.dart';
import '../models/scanned_device.dart';

class WifiScanner {
  static const EventChannel _wifiRssiChannel =
      EventChannel('com.sigdetect/wifi_rssi');

  Timer? _cacheTimer;
  Timer? _scanTimer;
  StreamSubscription? _pushSub;
  StreamSubscription? _rssiSub;
  final _controller = StreamController<List<ScannedDevice>>.broadcast();

  /// Last BSSID→RSSI snapshot, used to dedup emissions.
  Map<String, int> _lastEmitted = {};
  List<ScannedDevice> _lastScanDevices = [];
  ScannedDevice? _connectedLiveDevice;
  bool _wifiEnabled = true;
  int? _configuredScanIntervalSeconds;
  DateTime? _lastScanRequestAt;
  DateTime? _lastScanResultsAt;
  double? _observedScanIntervalSeconds;

  /// Updated when emitted results actually change (not on every cache read).
  DateTime? lastFreshResults;
  DateTime? get lastScanObservedAt => _lastScanResultsAt;
  String? get liveConnectedBssid => _connectedLiveDevice?.id;
  bool get wifiEnabled => _wifiEnabled;
  int? get expectedScanIntervalSeconds {
    final observed = _observedScanIntervalSeconds;
    if (observed != null) {
      return observed.round().clamp(5, 120);
    }
    return _configuredScanIntervalSeconds;
  }

  /// Estimated time until the next throttled WiFi AP scan result.
  /// Derived from configured interval and observed scan-result cadence.
  Duration? get expectedNextUpdateIn {
    final interval = expectedScanIntervalSeconds;
    if (interval == null) return null;

    final anchor = _lastScanResultsAt ?? _lastScanRequestAt;
    if (anchor == null) return null;

    final dueAt = anchor.add(Duration(seconds: interval));
    final remaining = dueAt.difference(DateTime.now());
    return remaining.isNegative ? Duration.zero : remaining;
  }

  Stream<List<ScannedDevice>> get results => _controller.stream;

  /// WHY: WiFi scanning only works on Android. iOS has no public API for
  /// WiFi AP discovery. On non-Android platforms, emit empty list.
  Future<void> startScan() async {
    if (!Platform.isAndroid) {
      _controller.add([]);
      return;
    }

    // Determine request cadence + expected OS scan cadence.
    final schedule = await _platformScanSchedule();

    // Listen for results pushed by the OS — fires when ANY app (including
    // system Settings) triggers a scan, so we react immediately.
    _configuredScanIntervalSeconds = schedule.expectedIntervalSeconds;
    _pushSub =
        WiFiScan.instance.onScannedResultsAvailable.listen(_onScanResultsAvailable);
    _rssiSub = _wifiRssiChannel.receiveBroadcastStream().listen(
      _onRssiEvent,
      onError: (Object e) => debugPrint('WiFi RSSI stream error: $e'),
    );

    // WHY: Emit cached results immediately so discovery isn't blocked waiting
    // for a fresh scan (which Android throttles to ~4 per 2 min).
    final cached = await WiFiScan.instance.getScannedResults();
    _emitDeduped(cached);

    // Request an initial fresh scan.
    await _triggerScan();

    // Cache timer: read OS cache every 3s. No throttle risk — just reads.
    // Catches results from system-initiated scans (auto-connect, other apps).
    _cacheTimer = Timer.periodic(const Duration(seconds: 1), (_) => _readCache());

    // Scan timer: request scans frequently; Android OS throttle decides when
    // a real scan can occur. This catches updates as soon as allowed.
    _scanTimer = Timer.periodic(
      Duration(seconds: schedule.requestIntervalSeconds),
      (_) => _triggerScan(),
    );
  }

  /// Returns scan scheduling for current Android API level.
  /// requestIntervalSeconds:
  ///   How often we ask for scans (frequent probing to catch earliest allowed).
  /// expectedIntervalSeconds:
  ///   User-facing expected cadence under OS throttling.
  Future<({int requestIntervalSeconds, int expectedIntervalSeconds})>
      _platformScanSchedule() async {
    try {
      final info = await DeviceInfoPlugin().androidInfo;
      final sdk = info.version.sdkInt;
      if (sdk >= 28) {
        debugPrint('WiFi: API $sdk -> request every 1s, expect ~30s scans');
        return (requestIntervalSeconds: 1, expectedIntervalSeconds: 30);
      }
      debugPrint('WiFi: API $sdk -> request every 1s, expect ~5s scans');
      return (requestIntervalSeconds: 1, expectedIntervalSeconds: 5);
    } catch (e) {
      debugPrint(
          'WiFi: Could not detect API level ($e), request every 1s (expect ~30s)');
      return (requestIntervalSeconds: 1, expectedIntervalSeconds: 30);
    }
  }

  Future<void> _triggerScan() async {
    final canScan = await WiFiScan.instance.canStartScan();
    if (canScan != CanStartScan.yes) return;
    _lastScanRequestAt = DateTime.now();
    await WiFiScan.instance.startScan();
  }

  Future<void> _readCache() async {
    final cached = await WiFiScan.instance.getScannedResults();
    _emitDeduped(cached);
  }

  /// Converts access points to ScannedDevices and emits only if results
  /// actually changed (avoids pointless UI rebuilds from stale cache reads).
  void _emitDeduped(List<WiFiAccessPoint> accessPoints) {
    _lastScanDevices = accessPoints
        .where((ap) => ap.ssid.isNotEmpty)
        .map((ap) => ScannedDevice(
              name: ap.ssid,
              id: ap.bssid,
              rssi: ap.level,
              source: DeviceSource.wifi,
              frequency: ap.frequency,
            ))
        .toList();
    _emitMerged();
  }

  void _onScanResultsAvailable(List<WiFiAccessPoint> accessPoints) {
    final now = DateTime.now();
    final previous = _lastScanResultsAt;
    if (previous != null) {
      final seconds = now.difference(previous).inMilliseconds / 1000.0;
      // WHY: EMA keeps this stable under occasional delayed/early scans.
      _observedScanIntervalSeconds = _observedScanIntervalSeconds == null
          ? seconds
          : (_observedScanIntervalSeconds! * 0.7) + (seconds * 0.3);
    }
    _lastScanResultsAt = now;
    _emitDeduped(accessPoints);
  }

  void _onRssiEvent(dynamic event) {
    if (event is! Map) return;

    // WHY: Track WiFi adapter on/off from native. Force re-emit on change
    // so AppState/UI can show hardware-off state immediately.
    if (event.containsKey('wifiEnabled')) {
      final enabled = event['wifiEnabled'] == true;
      if (enabled != _wifiEnabled) {
        _wifiEnabled = enabled;
        _lastEmitted = {};
      }
    }

    final connected = event['connected'] == true;
    if (!connected) {
      _connectedLiveDevice = null;
      _emitMerged();
      return;
    }

    final ssid = (event['ssid'] as String?)?.trim() ?? '';
    final bssid = (event['bssid'] as String?)?.trim() ?? '';
    final rssi = event['rssi'];
    final frequency = event['frequency'] as int?;
    if (ssid.isEmpty || bssid.isEmpty || rssi is! int) return;

    _connectedLiveDevice = ScannedDevice(
      name: ssid,
      id: bssid,
      rssi: rssi,
      source: DeviceSource.wifi,
      frequency: frequency,
    );
    _emitMerged();
  }

  void _emitMerged() {
    final merged = <ScannedDevice>[..._lastScanDevices];
    final live = _connectedLiveDevice;
    if (live != null) {
      final i = merged.indexWhere((d) => d.id == live.id);
      if (i >= 0) {
        merged[i] = live;
      } else {
        merged.add(live);
      }
    }

    final snapshot = {for (var d in merged) d.id: d.rssi};

    if (_snapshotChanged(snapshot)) {
      _lastEmitted = snapshot;
      lastFreshResults = DateTime.now();
      _controller.add(merged);
    }
  }

  bool _snapshotChanged(Map<String, int> current) {
    if (current.length != _lastEmitted.length) return true;
    for (final entry in current.entries) {
      if (_lastEmitted[entry.key] != entry.value) return true;
    }
    return false;
  }

  Future<void> stopScan() async {
    _cacheTimer?.cancel();
    _cacheTimer = null;
    _scanTimer?.cancel();
    _scanTimer = null;
    await _pushSub?.cancel();
    _pushSub = null;
    await _rssiSub?.cancel();
    _rssiSub = null;
    _lastEmitted = {};
    _lastScanDevices = [];
    _connectedLiveDevice = null;
    _wifiEnabled = true;
    _configuredScanIntervalSeconds = null;
    _lastScanRequestAt = null;
    _lastScanResultsAt = null;
    _observedScanIntervalSeconds = null;
    lastFreshResults = null;
  }

  void dispose() {
    stopScan();
    _controller.close();
  }
}
