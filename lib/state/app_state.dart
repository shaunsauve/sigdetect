import 'dart:async';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:wifi_scan/wifi_scan.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../models/scanned_device.dart';
import '../models/match_result.dart';
import '../models/announcement.dart';
import '../services/ble_scanner.dart';
import '../services/wifi_scanner.dart';
import '../services/match_engine.dart';
import '../services/permission_handler.dart';
import '../services/audio_engine.dart';
import '../services/search_history.dart';
import '../services/announcement_service.dart';

class _MovingAverage {
  final int size;
  final List<int> _samples = [];
  _MovingAverage(this.size);
  void add(int sample) { _samples.add(sample); if (_samples.length > size) _samples.removeAt(0); }
  int get average { if (_samples.isEmpty) return 0; return (_samples.reduce((a, b) => a + b) / _samples.length).round(); }
}

class ScanUpdate {
  final DateTime timestamp;
  final int matched;
  final int total;
  ScanUpdate({required this.timestamp, required this.matched, required this.total});
}

class AppState extends ChangeNotifier {
  final _bleScanner = BleScanner();
  final _wifiScanner = WifiScanner();
  final _matchEngine = MatchEngine();
  final _permissionHandler = ScanPermissionHandler();
  final _audioEngine = AudioEngine();
  SharedPreferences? _prefs;
  SearchHistory? _searchHistory;
  Announcement? _announcement;
  String? _announcementDismissedHtml;
  String? _androidManufacturer;
  String? _androidModel;
  int? _androidSdkInt;

  String _query = '';
  String _wifiQuery = '';
  String _bleQuery = '';
  bool _useSeparateQueries = false;
  bool _showFilterInBasic = false;

  int _signalThreshold = 0;
  int _wifiThreshold = 0;
  int _bleThreshold = 0;

  ScanType _scanType = ScanType.both;
  AppMode _appMode = AppMode.basic;
  bool _scanning = false;
  bool _speakerEnabled = true;
  bool _showCounters = false;
  bool _keepScreenOn = true;
  bool _showConfigIcon = true;
  int _bleGracePeriod = 1;
  String? _selectedAudioDeviceId;
  
  bool _basicEnabled = true;
  bool _proximityEnabled = false;

  bool _lastBlePassed = false;
  bool _lastWifiPassed = false;
  bool _lastSelectedDevicePresent = false;
  
  bool _blePassed = false;
  bool _wifiPassed = false;
  
  List<ScannedDevice> _matchedDevices = [];
  final Map<String, double> _smoothedRssi = {};
  static const double _emaAlpha = 0.3;

  List<ScannedDevice> _bleDevices = [];
  List<ScannedDevice> _wifiDevices = [];
  
  DateTime? _bleLastMatchAt;
  DateTime? _wifiLastMatchAt;
  DateTime? _bleCycleStartAt;
  DateTime? _wifiCycleStartAt;

  final _bleIntervalsMs = _MovingAverage(5);
  final _wifiIntervalsMs = _MovingAverage(5);
  int _bleEstimatedIntervalMs = 15000;
  int _wifiEstimatedIntervalMs = 30000;

  final List<ScanUpdate> _bleUpdateHistory = [];
  final List<ScanUpdate> _wifiUpdateHistory = [];
  final List<BleDebugEvent> _bleDebugHistory = [];
  final Map<String, DateTime> _lastAboveThresholdAt = {};
  Set<String> _aboveThresholdIds = {};

  StreamSubscription? _bleSub;
  StreamSubscription? _wifiSub;
  StreamSubscription? _bleDebugSub;
  StreamSubscription? _bleAdapterSub;
  BluetoothAdapterState _bleAdapterState = BluetoothAdapterState.unknown;
  Timer? _bleLoopTimer;
  Timer? _bleFirstCallbackTimer;

  AppState() { _initDeviceInfo(); _initPrefs(); _bindBleDebug(); _listenBleAdapterState(); _audioEngine.onPulse = () => notifyListeners(); }

  // Getters
  String get query => _query;
  String get wifiQuery => _wifiQuery;
  String get bleQuery => _bleQuery;
  bool get useSeparateQueries => _useSeparateQueries;
  bool get showFilterInBasic => _showFilterInBasic;
  int get signalThreshold => _signalThreshold;
  int get wifiThreshold => _wifiThreshold;
  int get bleThreshold => _bleThreshold;

  int effectiveThreshold(DeviceSource source) {
    if (_useSeparateQueries) {
      return source == DeviceSource.wifi ? _wifiThreshold : _bleThreshold;
    }
    return _signalThreshold;
  }
  bool get basicEnabled => _basicEnabled;
  bool get proximityEnabled => _proximityEnabled;
  ScanType get scanType => _scanType;
  AppMode get appMode => _appMode;
  bool get scanning => _scanning;
  bool get speakerEnabled => _speakerEnabled;
  bool get showCounters => _showCounters;
  bool get keepScreenOn => _keepScreenOn;
  bool get showConfigIcon => _showConfigIcon;
  int get bleGracePeriod => _bleGracePeriod;
  List<ScannedDevice> get matchedDevices => List.unmodifiable(_matchedDevices);
  String? get error => _error; String? _error;
  String? get selectedAudioDeviceId => _selectedAudioDeviceId;
  DateTime get lastPulseTime => _audioEngine.lastPulseTime;
  SearchHistory? get searchHistory => _searchHistory;
  Announcement? get announcement => _announcement;
  bool get hasNewAnnouncement => _announcement != null && _announcement!.showDialog && _announcement!.html.isNotEmpty && _announcement!.html != _announcementDismissedHtml;
  void dismissAnnouncement() { if (_announcement != null) { _announcementDismissedHtml = _announcement!.html; _prefs?.setString('ann_dismissed_html', _announcement!.html); } }
  String? get liveConnectedWifiId => _wifiScanner.liveConnectedBssid;
  
  List<String> get wifiHistory => _prepHistory('wifi_history');
  List<String> get bleHistory => _prepHistory('ble_history');
  List<String> get combinedHistory => _prepHistory('combined_history');

  List<ScanUpdate> get bleUpdateHistory => List.unmodifiable(_bleUpdateHistory);
  List<ScanUpdate> get wifiUpdateHistory => List.unmodifiable(_wifiUpdateHistory);
  List<BleDebugEvent> get bleDebugHistory => List.unmodifiable(_bleDebugHistory);
  bool get isBluetoothOn => _bleAdapterState != BluetoothAdapterState.off;
  bool get isWifiOn => _wifiScanner.wifiEnabled;
  bool isEffectivelyAboveThreshold(String deviceId) => _aboveThresholdIds.contains(deviceId);

  List<String> _prepHistory(String key) {
    final list = _prefs?.getStringList(key) ?? [];
    final List<String> result = List.from(list);
    if (!result.contains('*')) result.add('*');
    return result;
  }

  bool get blePassed => _blePassed;
  bool get wifiPassed => _wifiPassed;
  DateTime? get bleLastMatchAt => _bleLastMatchAt;
  DateTime? get wifiLastMatchAt => _wifiLastMatchAt;
  DateTime? get bleCycleStartAt => _bleCycleStartAt;
  DateTime? get wifiCycleStartAt => _wifiCycleStartAt;
  
  int get bleCycleDurationMs => _bleEstimatedIntervalMs;
  int get wifiCycleDurationMs => _wifiEstimatedIntervalMs;
  
  int get bleMatchedCount => _matchedDevices.where((d) => d.source == DeviceSource.ble).length;
  int get wifiMatchedCount => _matchedDevices.where((d) => d.source == DeviceSource.wifi).length;
  int get bleTotalCount => _bleDevices.length;
  int get wifiTotalCount => _wifiDevices.length;

  Future<void> _initDeviceInfo() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final info = await DeviceInfoPlugin().androidInfo;
      _androidManufacturer = info.manufacturer; _androidModel = info.model; _androidSdkInt = info.version.sdkInt;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _initPrefs() async {
    _prefs = await SharedPreferences.getInstance();
    _query = _prefs?.getString('query') ?? '';
    _wifiQuery = _prefs?.getString('wifi_query') ?? '';
    _bleQuery = _prefs?.getString('ble_query') ?? '';
    _useSeparateQueries = _prefs?.getBool('use_separate_queries') ?? false;
    _showFilterInBasic = _prefs?.getBool('show_filter_in_basic') ?? false;
    _signalThreshold = _prefs?.getInt('signal_threshold') ?? 0;
    _wifiThreshold = _prefs?.getInt('wifi_threshold') ?? 0;
    _bleThreshold = _prefs?.getInt('ble_threshold') ?? 0;
    _basicEnabled = _prefs?.getBool('basic_enabled') ?? true;
    _proximityEnabled = _prefs?.getBool('proximity_enabled') ?? false;
    _showCounters = _prefs?.getBool('show_counters') ?? false;
    _keepScreenOn = _prefs?.getBool('keep_screen_on') ?? true;
    _showConfigIcon = _prefs?.getBool('show_config_icon') ?? true;
    _speakerEnabled = _prefs?.getBool('speaker_enabled') ?? true;
    _bleGracePeriod = _prefs?.getInt('ble_grace_period') ?? 1;
    _searchHistory = SearchHistory(_prefs!);
    _audioEngine.enabled = _speakerEnabled;
    _announcementDismissedHtml = _prefs?.getString('ann_dismissed_html');
    final count = (_prefs!.getInt('ann_invocation_count') ?? 0) + 1; _prefs!.setInt('ann_invocation_count', count);
    var installId = _prefs!.getString('ann_install_id');
    if (installId == null) { installId = AnnouncementService.generateInstallId(); _prefs!.setString('ann_install_id', installId); }
    notifyListeners(); _checkAnnouncement(installId, count);
  }

  Future<void> _checkAnnouncement(String installId, int invocationCount) async {
    try {
      final searches = _searchHistory?.entries.map((e) => e.query).toList() ?? [];
      final result = await AnnouncementService.checkForAnnouncement(installationId: installId, invocationCount: invocationCount, searches: searches);
      if (result != null) {
        _announcement = result; _prefs?.setString('ann_cached_html', result.html); _prefs?.setBool('ann_cached_show_dialog', result.showDialog);
      } else {
        final cachedHtml = _prefs?.getString('ann_cached_html');
        if (cachedHtml != null) { _announcement = Announcement(html: cachedHtml, showDialog: _prefs?.getBool('ann_cached_show_dialog') ?? false); }
      }
      notifyListeners();
    } catch (_) {}
  }

  void _bindBleDebug() {
    _bleDebugSub = _bleScanner.debugEvents.listen((event) {
      _bleDebugHistory.insert(0, event);
      if (_bleDebugHistory.length > 50) _bleDebugHistory.removeLast();
      notifyListeners();
    });
  }

  void _listenBleAdapterState() {
    _bleAdapterSub = FlutterBluePlus.adapterState.listen((state) {
      _bleAdapterState = state;
      notifyListeners();
    });
  }
  
  void setShowCounters(bool value) { _showCounters = value; _prefs?.setBool('show_counters', value); notifyListeners(); }
  void setKeepScreenOn(bool value) { _keepScreenOn = value; _prefs?.setBool('keep_screen_on', value); _updateWakelock(); notifyListeners(); }
  void setConfigIconVisible(bool value) { _showConfigIcon = value; _prefs?.setBool('show_config_icon', value); notifyListeners(); }
  void setSpeakerEnabled(bool value) { _speakerEnabled = value; _prefs?.setBool('speaker_enabled', value); _audioEngine.enabled = value; notifyListeners(); }
  void _updateWakelock() { if (_scanning && _keepScreenOn) { WakelockPlus.enable(); } else { WakelockPlus.disable(); } }
  void setBleGracePeriod(int value) { _bleGracePeriod = value.clamp(0, 10); _prefs?.setInt('ble_grace_period', _bleGracePeriod); _bleScanner.setGracePeriod(_bleGracePeriod); notifyListeners(); }
  void setQuery(String value) { _query = value; _prefs?.setString('query', value); notifyListeners(); }
  void setWifiQuery(String value) { _wifiQuery = value; _prefs?.setString('wifi_query', value); notifyListeners(); }
  void setBleQuery(String value) { _bleQuery = value; _prefs?.setString('ble_query', value); notifyListeners(); }
  void setUseSeparateQueries(bool value) { _useSeparateQueries = value; _prefs?.setBool('use_separate_queries', value); notifyListeners(); }
  void setShowFilterInBasic(bool value) { _showFilterInBasic = value; _prefs?.setBool('show_filter_in_basic', value); notifyListeners(); }
  void setSignalThreshold(int value) { _signalThreshold = value == 0 ? 0 : value.clamp(-100, -30); _prefs?.setInt('signal_threshold', _signalThreshold); notifyListeners(); }
  void setWifiThreshold(int value) { _wifiThreshold = value == 0 ? 0 : value.clamp(-100, -30); _prefs?.setInt('wifi_threshold', _wifiThreshold); notifyListeners(); }
  void setBleThreshold(int value) { _bleThreshold = value == 0 ? 0 : value.clamp(-100, -30); _prefs?.setInt('ble_threshold', _bleThreshold); notifyListeners(); }
  
  void setBasicEnabled(bool value) {
    if (!value && !_proximityEnabled) return;
    _basicEnabled = value; _prefs?.setBool('basic_enabled', value); notifyListeners();
  }
  void setProximityEnabled(bool value) {
    if (!value && !_basicEnabled) return;
    _proximityEnabled = value; _prefs?.setBool('proximity_enabled', value); notifyListeners();
  }

  void setScanType(ScanType value) { _scanType = value; notifyListeners(); }
  void setAppMode(AppMode value) { _appMode = value; if (_appMode == AppMode.basic) { _audioEngine.stopPulse(); } notifyListeners(); }
  void toggleSpeaker() { setSpeakerEnabled(!_speakerEnabled); }

  void toggleTracking(String deviceId) {
    if (_selectedAudioDeviceId == deviceId) { _selectedAudioDeviceId = null; _audioEngine.stopPulse(); }
    else { _selectedAudioDeviceId = deviceId; final smoothed = _smoothedRssi[deviceId]?.toInt(); if (smoothed != null) { _audioEngine.stopPulse(); _audioEngine.updatePulse(smoothed); } }
    notifyListeners();
  }

  void _saveHistory(String key, String value) {
    if (value.isEmpty || value == '*') return;
    final list = _prefs?.getStringList(key) ?? [];
    list.remove(value);
    list.insert(0, value);
    if (list.length > 3) list.removeLast();
    _prefs?.setStringList(key, list);
  }

  Future<void> startScan() async {
    _error = null;
    if (_useSeparateQueries) {
      _saveHistory('wifi_history', _wifiQuery);
      _saveHistory('ble_history', _bleQuery);
    } else {
      _saveHistory('combined_history', _query);
    }
    
    final granted = await _permissionHandler.ensurePermissions(_scanType);
    if (!granted) {
      final permanent = await _permissionHandler.anyPermanentlyDenied(_scanType);
      _error = permanent ? 'Permissions permanently denied. Open Settings.' : 'Permissions not granted.';
      notifyListeners(); return;
    }
    _scanning = true; _matchEngine.reset();
    _bleDevices = []; _wifiDevices = [];
    _blePassed = false; _wifiPassed = false; 
    _lastBlePassed = false; _lastWifiPassed = false; _lastSelectedDevicePresent = false;
    _bleLastMatchAt = null; _wifiLastMatchAt = null; _bleCycleStartAt = DateTime.now(); _wifiCycleStartAt = DateTime.now();
    _bleUpdateHistory.clear(); _wifiUpdateHistory.clear();
    _matchedDevices = []; _smoothedRssi.clear(); _selectedAudioDeviceId = null;
    _audioEngine.enabled = _speakerEnabled;
    _updateWakelock();
    notifyListeners();

    if (_scanType == ScanType.ble || _scanType == ScanType.both) {
      _bleSub = _bleScanner.results.listen((devices) {
        if (_bleCycleStartAt != null) {
          final int elapsedMs = DateTime.now().difference(_bleCycleStartAt!).inMilliseconds;
          if (elapsedMs > 100) {
            _bleIntervalsMs.add(elapsedMs);
            _bleEstimatedIntervalMs = ((elapsedMs * 0.7) + (_bleIntervalsMs.average * 0.3)).round().clamp(100, 60000);
          }
        }
        _bleCycleStartAt = DateTime.now();
        _bleDevices = devices; 
        _processResults(source: DeviceSource.ble);
      });
      _bleLoopTimer?.cancel();
      _bleLoopTimer = Timer.periodic(const Duration(seconds: 15), (_) {
        if (_scanning && (_scanType == ScanType.ble || _scanType == ScanType.both)) {
          _bleScanner.startScan(gracePeriodSeconds: _bleGracePeriod);
        }
      });
      await _bleScanner.startScan(gracePeriodSeconds: _bleGracePeriod);
    }
    if (_scanType == ScanType.wifi || _scanType == ScanType.both) {
      _wifiSub = _wifiScanner.results.listen((devices) {
        if (_wifiCycleStartAt != null) {
          final int elapsedMs = DateTime.now().difference(_wifiCycleStartAt!).inMilliseconds;
          if (elapsedMs > 500) {
            _wifiIntervalsMs.add(elapsedMs);
            _wifiEstimatedIntervalMs = ((elapsedMs * 0.7) + (_wifiIntervalsMs.average * 0.3)).round().clamp(500, 120000);
          }
        }
        _wifiCycleStartAt = DateTime.now();
        _wifiDevices = devices; 
        _processResults(source: DeviceSource.wifi);
      });
      await _wifiScanner.startScan();
    }
  }

  bool _isMatch(String deviceName, String query) {
    if (query.isEmpty) return false;
    if (query == '*') return true;
    return deviceName.toLowerCase().contains(query.toLowerCase());
  }

  // WHY: threshold is actual dBm (e.g. -70). 0 = off (no filtering).
  // Signal must be stronger (less negative) than threshold to pass.
  bool _meetsThreshold(int rssi, int threshold) {
    if (threshold == 0) return true;
    return rssi > threshold;
  }

  void _processResults({DeviceSource? source}) {
    final allDevices = [..._bleDevices, ..._wifiDevices];
    final String wifiQ = _useSeparateQueries ? _wifiQuery : _query;
    final String bleQ = _useSeparateQueries ? _bleQuery : _query;
    final wifiThresh = effectiveThreshold(DeviceSource.wifi);
    final bleThresh = effectiveThreshold(DeviceSource.ble);
    final now = DateTime.now();
    // WHY: Proximity mode shows all name-matched devices (greyed out if below
    // threshold). Compute name-only matches first, then apply threshold with grace.
    final wifiNameMatches = allDevices.where((d) => d.source == DeviceSource.wifi && _isMatch(d.name, wifiQ)).toList();
    final bleNameMatches = allDevices.where((d) => d.source == DeviceSource.ble && _isMatch(d.name, bleQ)).toList();
    // Record when each device is strictly above threshold
    for (final d in [...bleNameMatches, ...wifiNameMatches]) {
      final thresh = d.source == DeviceSource.wifi ? wifiThresh : bleThresh;
      if (thresh == 0 || _meetsThreshold(d.rssi, thresh)) {
        _lastAboveThresholdAt[d.id] = now;
      }
    }
    // WHY: Grace period prevents flicker when signal briefly dips below threshold.
    // Device stays "matched" for grace period after dropping below.
    bool meetsWithGrace(ScannedDevice d, int thresh) {
      if (thresh == 0 || _meetsThreshold(d.rssi, thresh)) return true;
      final lastAbove = _lastAboveThresholdAt[d.id];
      return lastAbove != null && now.difference(lastAbove).inSeconds <= _bleGracePeriod;
    }
    final wifiMatches = wifiNameMatches.where((d) => meetsWithGrace(d, wifiThresh)).toList();
    final bleMatches = bleNameMatches.where((d) => meetsWithGrace(d, bleThresh)).toList();
    _aboveThresholdIds = {...wifiMatches.map((d) => d.id), ...bleMatches.map((d) => d.id)};

    if (source == DeviceSource.ble || source == null) {
      _bleUpdateHistory.insert(0, ScanUpdate(timestamp: now, matched: bleMatches.length, total: _bleDevices.length));
      if (_bleUpdateHistory.length > 5) _bleUpdateHistory.removeLast();

      if (bleMatches.isNotEmpty) { _bleLastMatchAt = now; _blePassed = true; }
      else if (source == DeviceSource.ble) {
        final secondsSinceMatch = _bleLastMatchAt == null ? 999 : now.difference(_bleLastMatchAt!).inSeconds;
        if (secondsSinceMatch > _bleGracePeriod) { _blePassed = false; }
      }
    }
    if (source == DeviceSource.wifi || source == null) {
      _wifiUpdateHistory.insert(0, ScanUpdate(timestamp: now, matched: wifiMatches.length, total: _wifiDevices.length));
      if (_wifiUpdateHistory.length > 5) _wifiUpdateHistory.removeLast();

      if (wifiMatches.isNotEmpty) { _wifiLastMatchAt = now; _wifiPassed = true; }
      else if (source == DeviceSource.wifi) { _wifiPassed = false; }
    }

    final matchResult = MatchResult(matched: [...bleMatches, ...wifiMatches], discovered: [], lost: []);
    List<ScannedDevice> effectiveMatched;
    if (_appMode == AppMode.metalDetector) { effectiveMatched = [...bleNameMatches, ...wifiNameMatches]; }
    else {
      final List<ScannedDevice> results = [];
      if (_blePassed) results.addAll(bleMatches);
      if (_wifiPassed) results.addAll(wifiMatches);
      effectiveMatched = results;
    }

    _updateSmoothing(effectiveMatched); _handleAudioEvents(matchResult);
    _matchedDevices = effectiveMatched.map((d) {
      final smoothed = _smoothedRssi[d.id] ?? d.rssi.toDouble();
      return ScannedDevice(name: d.name, id: d.id, rssi: smoothed.toInt(), source: d.source, frequency: d.frequency);
    }).toList();
    notifyListeners();
  }

  void _updateSmoothing(List<ScannedDevice> matched) {
    for (var device in matched) {
      final current = device.rssi.toDouble(); final prev = _smoothedRssi[device.id] ?? current;
      _smoothedRssi[device.id] = (current * _emaAlpha) + (prev * (1 - _emaAlpha));
    }
    final currentIds = matched.map((d) => d.id).toSet();
    _smoothedRssi.removeWhere((id, _) => !currentIds.contains(id));
  }

  void _handleAudioEvents(MatchResult result) {
    if (_appMode == AppMode.basic) {
      _audioEngine.stopPulse();
      if (_lastBlePassed != _blePassed) { if (_blePassed) _audioEngine.playDiscovery(); else _audioEngine.playLoss(); }
      _lastBlePassed = _blePassed;
      if (_lastWifiPassed != _wifiPassed) { if (_wifiPassed) _audioEngine.playDiscovery(); else _audioEngine.playLoss(); }
      _lastWifiPassed = _wifiPassed;
      return;
    }
    if (_selectedAudioDeviceId != null) {
      final isNowPresent = result.matched.any((d) => d.id == _selectedAudioDeviceId);
      if (isNowPresent && !_lastSelectedDevicePresent) { _audioEngine.playDiscovery(); }
      else if (!isNowPresent && _lastSelectedDevicePresent) { _audioEngine.playLoss(); }
      _lastSelectedDevicePresent = isNowPresent;
      if (isNowPresent) {
        final device = result.matched.firstWhere((d) => d.id == _selectedAudioDeviceId);
        final smoothed = _smoothedRssi[device.id]?.toInt() ?? device.rssi; _audioEngine.updatePulse(smoothed);
      } else { _audioEngine.stopPulse(); }
    } else { _audioEngine.stopPulse(); _lastSelectedDevicePresent = false; }
  }

  void resetToDefaults() {
    _query = ''; _wifiQuery = ''; _bleQuery = '';
    _useSeparateQueries = false; _showFilterInBasic = false;
    _signalThreshold = 0; _wifiThreshold = 0; _bleThreshold = 0;
    _basicEnabled = true; _proximityEnabled = false;
    _scanType = ScanType.both;
    _showCounters = false; _keepScreenOn = true;
    _showConfigIcon = true;
    _speakerEnabled = true; _audioEngine.enabled = true;
    _bleGracePeriod = 1;
    _prefs?.setString('query', ''); _prefs?.setString('wifi_query', ''); _prefs?.setString('ble_query', '');
    _prefs?.setBool('use_separate_queries', false); _prefs?.setBool('show_filter_in_basic', false);
    _prefs?.setInt('signal_threshold', 0); _prefs?.setInt('wifi_threshold', 0); _prefs?.setInt('ble_threshold', 0);
    _prefs?.setBool('basic_enabled', true); _prefs?.setBool('proximity_enabled', false);
    _prefs?.setBool('show_counters', false); _prefs?.setBool('keep_screen_on', true);
    _prefs?.setBool('show_config_icon', true); _prefs?.setBool('speaker_enabled', true);
    _prefs?.setInt('ble_grace_period', 1);
    _updateWakelock();
    notifyListeners();
  }

  Map<String, dynamic> exportConfig() {
    return {
      'query': _query, 'wifi_query': _wifiQuery, 'ble_query': _bleQuery,
      'use_separate_queries': _useSeparateQueries, 'show_filter_in_basic': _showFilterInBasic,
      'signal_threshold': _signalThreshold, 'wifi_threshold': _wifiThreshold, 'ble_threshold': _bleThreshold,
      'basic_enabled': _basicEnabled, 'proximity_enabled': _proximityEnabled,
      'scan_type': _scanType.name,
      'show_counters': _showCounters, 'keep_screen_on': _keepScreenOn,
      'show_config_icon': _showConfigIcon, 'speaker_enabled': _speakerEnabled,
      'ble_grace_period': _bleGracePeriod,
    };
  }

  void importConfig(Map<String, dynamic> c) {
    if (c['query'] is String) { _query = c['query']; _prefs?.setString('query', _query); }
    if (c['wifi_query'] is String) { _wifiQuery = c['wifi_query']; _prefs?.setString('wifi_query', _wifiQuery); }
    if (c['ble_query'] is String) { _bleQuery = c['ble_query']; _prefs?.setString('ble_query', _bleQuery); }
    if (c['use_separate_queries'] is bool) { _useSeparateQueries = c['use_separate_queries']; _prefs?.setBool('use_separate_queries', _useSeparateQueries); }
    if (c['show_filter_in_basic'] is bool) { _showFilterInBasic = c['show_filter_in_basic']; _prefs?.setBool('show_filter_in_basic', _showFilterInBasic); }
    if (c['signal_threshold'] is int) { final v = c['signal_threshold'] as int; _signalThreshold = v == 0 ? 0 : v.clamp(-100, -30); _prefs?.setInt('signal_threshold', _signalThreshold); }
    if (c['wifi_threshold'] is int) { final v = c['wifi_threshold'] as int; _wifiThreshold = v == 0 ? 0 : v.clamp(-100, -30); _prefs?.setInt('wifi_threshold', _wifiThreshold); }
    if (c['ble_threshold'] is int) { final v = c['ble_threshold'] as int; _bleThreshold = v == 0 ? 0 : v.clamp(-100, -30); _prefs?.setInt('ble_threshold', _bleThreshold); }
    // WHY: Enable-before-disable to avoid triggering "can't disable both" guard.
    if (c['basic_enabled'] == true) { _basicEnabled = true; _prefs?.setBool('basic_enabled', true); }
    if (c['proximity_enabled'] == true) { _proximityEnabled = true; _prefs?.setBool('proximity_enabled', true); }
    if (c['basic_enabled'] == false && _proximityEnabled) { _basicEnabled = false; _prefs?.setBool('basic_enabled', false); }
    if (c['proximity_enabled'] == false && _basicEnabled) { _proximityEnabled = false; _prefs?.setBool('proximity_enabled', false); }
    if (c['scan_type'] is String) { final matches = ScanType.values.where((e) => e.name == c['scan_type']); if (matches.isNotEmpty) _scanType = matches.first; }
    if (c['show_counters'] is bool) { _showCounters = c['show_counters']; _prefs?.setBool('show_counters', _showCounters); }
    if (c['keep_screen_on'] is bool) { _keepScreenOn = c['keep_screen_on']; _prefs?.setBool('keep_screen_on', _keepScreenOn); _updateWakelock(); }
    if (c['show_config_icon'] is bool) { _showConfigIcon = c['show_config_icon']; _prefs?.setBool('show_config_icon', _showConfigIcon); }
    if (c['speaker_enabled'] is bool) { _speakerEnabled = c['speaker_enabled']; _prefs?.setBool('speaker_enabled', _speakerEnabled); _audioEngine.enabled = _speakerEnabled; }
    if (c['ble_grace_period'] is int) { _bleGracePeriod = (c['ble_grace_period'] as int).clamp(0, 10); _prefs?.setInt('ble_grace_period', _bleGracePeriod); _bleScanner.setGracePeriod(_bleGracePeriod); }
    notifyListeners();
  }

  void softRestart() {
    _matchEngine.reset(); _blePassed = false; _wifiPassed = false; 
    _lastBlePassed = false; _lastWifiPassed = false; _lastSelectedDevicePresent = false;
    _bleLastMatchAt = null; _wifiLastMatchAt = null;
    _bleCycleStartAt = DateTime.now(); _wifiCycleStartAt = DateTime.now();
    _bleUpdateHistory.clear(); _wifiUpdateHistory.clear();
    _matchedDevices = []; _smoothedRssi.clear(); _lastAboveThresholdAt.clear(); _aboveThresholdIds = {}; _selectedAudioDeviceId = null; _error = null;
    notifyListeners();
  }

  Future<void> stopScan() async {
    _bleLoopTimer?.cancel(); _bleLoopTimer = null;
    await _bleScanner.stopScan(); await _wifiScanner.stopScan();
    await _bleSub?.cancel(); await _wifiSub?.cancel();
    _bleSub = null; _wifiSub = null; _scanning = false;
    _appMode = AppMode.basic;
    _matchedDevices = []; _matchEngine.reset(); _audioEngine.stopPulse();
    _smoothedRssi.clear(); _lastAboveThresholdAt.clear(); _aboveThresholdIds = {}; _selectedAudioDeviceId = null;
    _updateWakelock();
    notifyListeners();
  }

  @override
  void dispose() { _bleAdapterSub?.cancel(); _bleDebugSub?.cancel(); _bleLoopTimer?.cancel(); _bleScanner.dispose(); _wifiScanner.dispose(); _audioEngine.dispose(); super.dispose(); }
}
