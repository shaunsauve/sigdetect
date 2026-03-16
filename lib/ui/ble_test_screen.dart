import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../state/app_state.dart';

class BleTestScreen extends StatefulWidget {
  const BleTestScreen({super.key});

  @override
  State<BleTestScreen> createState() => _BleTestScreenState();
}

class _BleTestScreenState extends State<BleTestScreen> {
  bool _isLoggingActive = false;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: const Text('Hidden Control Panel', style: TextStyle(color: Colors.white, fontSize: 18)),
        leading: IconButton(icon: const Icon(Icons.arrow_back, color: Colors.white70), onPressed: () => Navigator.pop(context)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('SYSTEM OVERRIDES', style: TextStyle(color: Colors.blueAccent, fontWeight: FontWeight.bold, letterSpacing: 1.2, fontSize: 12)),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Colors.white.withOpacity(0.05), borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.white10)),
              child: Row(
                children: [
                  const Icon(Icons.settings, color: Colors.white70, size: 20),
                  const SizedBox(width: 12),
                  const Expanded(child: Text('Show Settings Icon', style: TextStyle(color: Colors.white, fontSize: 14))),
                  Switch(
                    value: state.showConfigIcon, 
                    onChanged: (v) => state.setConfigIconVisible(v),
                    activeColor: Colors.blueAccent,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            const Text('HARDWARE SCAN LOGGING', style: TextStyle(color: Colors.blueAccent, fontWeight: FontWeight.bold, letterSpacing: 1.2, fontSize: 12)),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                icon: Icon(_isLoggingActive ? Icons.stop : Icons.play_arrow),
                label: Text(_isLoggingActive ? 'Stop Raw BLE Scan Logging' : 'Start Raw BLE Scan Logging'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _isLoggingActive ? Colors.red.withOpacity(0.2) : Colors.green.withOpacity(0.2),
                  foregroundColor: _isLoggingActive ? Colors.redAccent : Colors.greenAccent,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                onPressed: () {
                  if (_isLoggingActive) {
                    state.stopScan();
                    setState(() => _isLoggingActive = false);
                  } else {
                    if (!state.isBluetoothOn) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Bluetooth is off. Enable it in system settings.'), backgroundColor: Colors.redAccent),
                      );
                      return;
                    }
                    state.startScan();
                    setState(() => _isLoggingActive = true);
                  }
                },
              ),
            ),
            if (!state.isBluetoothOn)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(children: [
                  const Icon(Icons.bluetooth_disabled, color: Colors.redAccent, size: 16),
                  const SizedBox(width: 8),
                  const Text('Bluetooth is off', style: TextStyle(color: Colors.redAccent, fontSize: 13)),
                ]),
              ),
            const SizedBox(height: 24),
            const Text('BLE DEBUG LOG (Real-time)', style: TextStyle(color: Colors.white38, fontWeight: FontWeight.bold, letterSpacing: 1.2, fontSize: 11)),
            const SizedBox(height: 12),
            Container(
              height: 400,
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: const Color(0xFF0A0A0A), borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.white10)),
              child: state.bleDebugHistory.isEmpty
                ? const Center(child: Text('Awaiting raw BLE stream...', style: TextStyle(color: Colors.white24, fontSize: 12, fontFamily: 'monospace')))
                : ListView.separated(
                    itemCount: state.bleDebugHistory.length,
                    separatorBuilder: (_, __) => const Divider(color: Colors.white10, height: 8),
                    itemBuilder: (context, index) {
                      final event = state.bleDebugHistory[index];
                      final time = '${event.timestamp.minute}:${event.timestamp.second}.${event.timestamp.millisecond}';
                      return Text(
                        '[$time] Raw: ${event.rawCount} | Named: ${event.namedCount} | Unnamed: ${event.unnamedCount}',
                        style: const TextStyle(color: Colors.greenAccent, fontSize: 11, fontFamily: 'monospace'),
                      );
                    },
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
