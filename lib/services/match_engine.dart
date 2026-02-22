import '../models/scanned_device.dart';
import '../models/match_result.dart';

class MatchEngine {
  /// IDs of devices that matched in the previous cycle.
  /// WHY: Track across cycles to compute discovery (new) and loss (gone) events.
  Set<String> _previousIds = {};

  /// Filter devices by case-insensitive substring match on name.
  /// Returns matched devices plus discovery/loss deltas.
  MatchResult filter(String query, List<ScannedDevice> devices) {
    if (query.isEmpty) {
      final lost = _previousIds.isNotEmpty
          ? devices.where((d) => _previousIds.contains(_key(d))).toList()
          : <ScannedDevice>[];
      _previousIds = {};
      return MatchResult(matched: [], discovered: [], lost: lost);
    }

    final queryLower = query.toLowerCase();
    final matched = devices
        .where((d) => d.name.toLowerCase().contains(queryLower))
        .toList();

    final currentIds = matched.map(_key).toSet();

    final discovered = matched
        .where((d) => !_previousIds.contains(_key(d)))
        .toList();

    // WHY: Loss = was in previous set but not in current. We only have IDs
    // for lost devices (the ScannedDevice objects are gone), so we build
    // placeholder entries. Consumers use loss events for audio triggers,
    // not for displaying device details.
    final lostIds = _previousIds.difference(currentIds);
    final lost = lostIds
        .map((key) => ScannedDevice(
              name: '',
              id: key,
              rssi: -100,
              source: DeviceSource.ble,
            ))
        .toList();

    _previousIds = currentIds;
    return MatchResult(matched: matched, discovered: discovered, lost: lost);
  }

  /// Unique key combining source and id to avoid cross-source collisions.
  String _key(ScannedDevice d) => '${d.source.name}:${d.id}';

  void reset() {
    _previousIds = {};
  }
}
