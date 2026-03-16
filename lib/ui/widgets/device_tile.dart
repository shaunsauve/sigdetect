import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/scanned_device.dart';
import '../../state/app_state.dart';

class DeviceTile extends StatefulWidget {
  final ScannedDevice device;

  const DeviceTile({super.key, required this.device});

  @override
  State<DeviceTile> createState() => _DeviceTileState();
}

class _DeviceTileState extends State<DeviceTile> with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;
  DateTime? _lastSeenPulse;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _pulseAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeOut),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  void _showDeviceDetails(BuildContext context, AppState state) {
    final isLiveConnected = widget.device.source == DeviceSource.wifi &&
        state.liveConnectedWifiId == widget.device.id;

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1A1A1A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        widget.device.name.isEmpty ? '[Unnamed Device]' : widget.device.name,
                        style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white54),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _detailRow(
                  'Source', 
                  '${widget.device.source.name.toUpperCase()} (${isLiveConnected ? "~1.0s" : (widget.device.source == DeviceSource.ble ? "Variable" : "~30.0s")})'
                ),
                _detailRow('ID/MAC', widget.device.id),
                _detailRow('Signal', '${widget.device.rssi} dBm'),
                if (widget.device.frequency != null)
                  _detailRow('Frequency', '${(widget.device.frequency! / 1000.0).toStringAsFixed(1)} GHz'),
                
                if (isLiveConnected) ...[
                  const SizedBox(height: 16),
                  const Divider(color: Colors.white10),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.lightGreenAccent.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Colors.lightGreenAccent.withValues(alpha: 0.3)),
                        ),
                        child: const Text(
                          'LIVE CONNECTION',
                          style: TextStyle(color: Colors.lightGreenAccent, fontSize: 11, fontWeight: FontWeight.bold),
                        ),
                      ),
                      const SizedBox(width: 12),
                      _helpBtn(
                        context, 
                        'Live Status', 
                        'Android allows real-time signal polling (every 1s) only for the WiFi network you are currently joined to. Other networks are throttled by the OS to once every 30s.'
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 24),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 80,
            child: Text(
              label,
              style: const TextStyle(color: Colors.white38, fontSize: 12, fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(color: Colors.white70, fontSize: 13, fontFamily: 'monospace'),
            ),
          ),
        ],
      ),
    );
  }

  void _showHelp(BuildContext context, String title, String content) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        title: Text(title, style: const TextStyle(color: Colors.white, fontSize: 18)),
        content: Text(content, style: const TextStyle(color: Colors.white70, fontSize: 14)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK')),
        ],
      ),
    );
  }

  Widget _helpBtn(BuildContext context, String title, String content) {
    return IconButton(
      icon: const Icon(Icons.help_outline, size: 18, color: Colors.blueAccent),
      onPressed: () => _showHelp(context, title, content),
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final isTracked = state.selectedAudioDeviceId == widget.device.id;
    final isLiveConnected = widget.device.source == DeviceSource.wifi &&
        state.liveConnectedWifiId == widget.device.id;
    final threshold = state.effectiveThreshold(widget.device.source);
    final belowThreshold = threshold != 0 && !state.isEffectivelyAboveThreshold(widget.device.id);

    // Pulse visually if tracked (independent of whether sound is globally muted)
    if (isTracked && state.lastPulseTime != _lastSeenPulse) {
      _lastSeenPulse = state.lastPulseTime;
      _pulseController.forward(from: 0.0);
    }

    return AnimatedBuilder(
      animation: _pulseAnimation,
      builder: (context, child) {
        return Container(
          margin: const EdgeInsets.symmetric(vertical: 6),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isTracked 
                ? Colors.blue.withValues(alpha: 0.1 + (0.2 * (1.0 - _pulseAnimation.value)))
                : Colors.white.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(12),
            border: isTracked 
                ? Border.all(color: Colors.blue.withValues(alpha: 0.5 * (1.0 - _pulseAnimation.value)))
                : null,
          ),
          child: child,
        );
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                widget.device.source == DeviceSource.ble ? Icons.bluetooth : Icons.wifi,
                size: 16,
                color: belowThreshold ? Colors.white24 : Colors.white70,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: InkWell(
                  onTap: () => _showDeviceDetails(context, state),
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          widget.device.name.isEmpty ? '[Unnamed]' : widget.device.name,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: belowThreshold ? Colors.white38 : Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      if (isLiveConnected) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.lightGreenAccent.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: Colors.lightGreenAccent.withValues(alpha: 0.7)),
                          ),
                          child: const Text(
                            'LIVE',
                            style: TextStyle(
                              color: Colors.lightGreenAccent,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              // TRACKING TOGGLE (Radar icon)
              IconButton(
                icon: Icon(
                  isTracked ? Icons.radar : Icons.radio_button_unchecked,
                  size: 20,
                  color: isTracked ? Colors.blueAccent : Colors.white24,
                ),
                onPressed: () => state.toggleTracking(widget.device.id),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
              const SizedBox(width: 12),
              Text(
                '${widget.device.rssi} dBm',
                style: TextStyle(color: belowThreshold ? Colors.white24 : Colors.white54, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _buildSignalBar(widget.device.rssi, threshold: threshold, belowThreshold: belowThreshold),
        ],
      ),
    );
  }

  Widget _buildSignalBar(int rssi, {int threshold = 0, bool belowThreshold = false}) {
    double pct = (rssi + 100) / 70.0;
    pct = pct.clamp(0.0, 1.0);
    // WHY: threshold is actual dBm (e.g. -70). Map to signal bar scale:
    // bar maps -100 (left) to -30 (right), same as (rssi+100)/70.
    final thresholdPct = threshold != 0 ? ((threshold + 100) / 70.0).clamp(0.0, 1.0) : 0.0;

    return SizedBox(
      height: threshold != 0 ? 14 : 6,
      child: LayoutBuilder(
        builder: (context, constraints) {
          return Stack(
            children: [
              // Signal bar pinned to bottom
              Positioned(
                left: 0, right: 0, bottom: 0,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: SizedBox(
                    height: 6,
                    child: Stack(children: [
                      Container(color: Colors.white10),
                      FractionallySizedBox(
                        widthFactor: pct,
                        child: Container(color: belowThreshold ? Colors.white24 : _getSignalColor(pct)),
                      ),
                    ]),
                  ),
                ),
              ),
              // Threshold tick spanning full height above bar
              if (threshold != 0)
                Positioned(
                  left: (constraints.maxWidth * thresholdPct - 1).clamp(0, constraints.maxWidth - 2),
                  top: 0,
                  bottom: 0,
                  child: Container(width: 2, color: Colors.white54),
                ),
            ],
          );
        },
      ),
    );
  }

  Color _getSignalColor(double pct) {
    if (pct > 0.7) return Colors.greenAccent;
    if (pct > 0.4) return Colors.orangeAccent;
    return Colors.redAccent;
  }
}
