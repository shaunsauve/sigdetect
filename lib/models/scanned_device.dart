enum AppMode { basic, metalDetector }

enum ScanType { ble, wifi, both }

enum DeviceSource { ble, wifi }

class ScannedDevice {
  final String name;
  final String id;
  final int rssi;
  final DeviceSource source;
  final int? frequency; // in MHz

  const ScannedDevice({
    required this.name,
    required this.id,
    required this.rssi,
    required this.source,
    this.frequency,
  });

  /// Two devices are "the same" if they share source + id.
  /// WHY: Needed for discovery/loss tracking across scan cycles.
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ScannedDevice && source == other.source && id == other.id;

  @override
  int get hashCode => Object.hash(source, id);
}
