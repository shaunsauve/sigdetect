import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class AudioEngine {
  final _playerDiscovery = AudioPlayer();
  final _playerLoss = AudioPlayer();
  final _playerPulse = AudioPlayer();

  bool enabled = true;
  bool hapticsEnabled = true;
  Timer? _pulseTimer;
  int _currentInterval = 2500;

  void Function()? onPulse;

  DateTime _lastPulseTime = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime get lastPulseTime => _lastPulseTime;

  AudioEngine() {
    _initPlayers();
  }

  Future<void> _initPlayers() async {
    debugPrint('AUDIO: Initializing AudioEngine...');
    try {
      await _playerDiscovery.setVolume(1.0);
      await _playerLoss.setVolume(1.0);
      await _playerPulse.setVolume(1.0);

      // WHY: Standard (mediaPlayer) mode — lowLatency doesn't produce
      // audio on all Android devices.
      await _playerDiscovery.setPlayerMode(PlayerMode.mediaPlayer);
      await _playerLoss.setPlayerMode(PlayerMode.mediaPlayer);
      await _playerPulse.setPlayerMode(PlayerMode.mediaPlayer);

      await Future.wait([
        _playerDiscovery.setSource(AssetSource('tones/discovery.wav')),
        _playerLoss.setSource(AssetSource('tones/loss.wav')),
        _playerPulse.setSource(AssetSource('tones/pulse.wav')),
      ]);

      _playerDiscovery.setReleaseMode(ReleaseMode.stop);
      _playerLoss.setReleaseMode(ReleaseMode.stop);
      _playerPulse.setReleaseMode(ReleaseMode.stop);

      debugPrint('AUDIO: Initialization complete.');
    } catch (e, stack) {
      debugPrint('AUDIO ERROR: Initialization failed: $e');
      debugPrint(stack.toString());
    }
  }

  /// Play a single pulse beep (for debug testing — not a repeating loop)
  void playSinglePulse() {
    _playerPulse.play(AssetSource('tones/pulse.wav'))
      .catchError((e) => debugPrint('AUDIO ERROR: Single pulse failed: $e'));
    if (hapticsEnabled) HapticFeedback.lightImpact();
  }

  void playDiscovery() {
    if (!enabled) return;
    _playerDiscovery.seek(Duration.zero).then((_) => _playerDiscovery.resume());
    if (hapticsEnabled) HapticFeedback.mediumImpact();
  }

  void playLoss() {
    if (!enabled) return;
    _playerLoss.seek(Duration.zero).then((_) => _playerLoss.resume());
    if (hapticsEnabled) HapticFeedback.mediumImpact();
  }

  void updatePulse(int rssi) {
    if (!enabled && !hapticsEnabled) {
      stopPulse();
      return;
    }

    // WHY: Quadratic curve makes interval changes dramatic near the device
    // while keeping distant signals clearly slow. Linear felt uniform.
    double pct = ((rssi + 100) / 70.0).clamp(0.0, 1.0);
    int newInterval = (2500 - (pct * pct * 2300)).toInt();
    int oldInterval = _currentInterval;
    _currentInterval = newInterval;

    if (_pulseTimer == null) {
      _startPulseLoop();
    } else if ((oldInterval - newInterval).abs() > 150) {
      // WHY: Cancel stale timer and reschedule at new rate immediately.
      // Don't play on reschedule to avoid double-beeps.
      _pulseTimer?.cancel();
      _pulseTimer = Timer(Duration(milliseconds: _currentInterval), _startPulseLoop);
    }
  }

  void stopPulse() {
    if (_pulseTimer != null) {
      _pulseTimer?.cancel();
      _pulseTimer = null;
    }
    _playerPulse.stop();
  }

  void _startPulseLoop() {
    _pulseTimer?.cancel();
    _playPulse();
    _pulseTimer = Timer(Duration(milliseconds: _currentInterval), _startPulseLoop);
  }

  void _playPulse() {
    if (!enabled && !hapticsEnabled) return;
    _lastPulseTime = DateTime.now();

    // WHY: Using play() instead of seek/resume because mediaPlayer mode
    // enters "completed" state after the 80ms WAV finishes. seek/resume
    // fails silently on a completed player, causing pulse to fire once then stop.
    if (enabled) {
      _playerPulse.play(AssetSource('tones/pulse.wav'))
        .catchError((e) => debugPrint('AUDIO ERROR: Pulse failed: $e'));
    }

    if (hapticsEnabled) {
      HapticFeedback.lightImpact();
    }

    onPulse?.call();
  }

  void dispose() {
    stopPulse();
    _playerDiscovery.dispose();
    _playerLoss.dispose();
    _playerPulse.dispose();
  }
}
