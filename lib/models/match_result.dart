import 'scanned_device.dart';

class MatchResult {
  /// Devices currently visible that match the query.
  final List<ScannedDevice> matched;

  /// Devices that appeared this cycle (not in previous cycle).
  final List<ScannedDevice> discovered;

  /// Devices that disappeared this cycle (were in previous, not now).
  final List<ScannedDevice> lost;

  const MatchResult({
    required this.matched,
    required this.discovered,
    required this.lost,
  });

  static const empty = MatchResult(matched: [], discovered: [], lost: []);
}
