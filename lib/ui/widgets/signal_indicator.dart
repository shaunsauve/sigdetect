import 'package:flutter/material.dart';

/// Visual RSSI bar. Maps dBm to 0-4 bars with color gradient.
class SignalIndicator extends StatelessWidget {
  final int rssi;

  const SignalIndicator({super.key, required this.rssi});

  @override
  Widget build(BuildContext context) {
    // WHY: RSSI typically ranges -100 (far) to -30 (close).
    // Normalize to 0.0–1.0 for display.
    final strength = ((rssi + 100) / 70).clamp(0.0, 1.0);
    final bars = (strength * 4).ceil().clamp(0, 4);
    final color = _colorForStrength(strength);

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: List.generate(4, (i) {
        final barHeight = 6.0 + (i * 4.0);
        final active = i < bars;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 1.0),
          child: Container(
            width: 4,
            height: barHeight,
            decoration: BoxDecoration(
              color: active ? color : Colors.grey.shade300,
              borderRadius: BorderRadius.circular(1),
            ),
          ),
        );
      }),
    );
  }

  Color _colorForStrength(double strength) {
    if (strength > 0.7) return Colors.green;
    if (strength > 0.4) return Colors.orange;
    return Colors.red;
  }
}
