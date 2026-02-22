import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import '../state/app_state.dart';

class BleTestScreen extends StatefulWidget {
  const BleTestScreen({super.key});

  @override
  State<BleTestScreen> createState() => _BleTestScreenState();
}

class _BleTestScreenState extends State<BleTestScreen> {
  BluetoothAdapterState _adapterState = BluetoothAdapterState.unknown;
  List<ScanResult> _scanResults = [];
  bool _isScanning = false;
  StreamSubscription? _adapterSub;
  StreamSubscription? _scanSub;
  String _log = '';

  @override
  void initState() {
    super.initState();
    _adapterSub = FlutterBluePlus.adapterState.listen((state) {
      setState(() => _adapterState = state);
      _addLog('Adapter: $state');
    });
  }

  @override
  void dispose() {
    _adapterSub?.cancel();
    _scanSub?.cancel();
    FlutterBluePlus.stopScan();
    super.dispose();
  }

  void _addLog(String msg) {
    final time = DateTime.now().toString().split(' ').last.substring(0, 8);
    setState(() {
      _log = '[$time] $msg\n$_log';
      if (_log.length > 2000) _log = _log.substring(0, 2000);
    });
  }

  Future<void> _requestPermissions() async {
    _addLog('Requesting permissions...');
    Map<Permission, PermissionStatus> statuses = await [
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.locationWhenInUse,
    ].request();
    
    statuses.forEach((permission, status) {
      _addLog('$permission: $status');
    });
  }

  Future<void> _startScan() async {
    _addLog('Starting scan...');
    setState(() {
      _scanResults = [];
      _isScanning = true;
    });

    try {
      _scanSub?.cancel();
      _scanSub = FlutterBluePlus.onScanResults.listen((results) {
        setState(() => _scanResults = results);
      }, onError: (e) {
        _addLog('Stream Error: $e');
      });

      await FlutterBluePlus.startScan(
        timeout: const Duration(seconds: 15),
        androidScanMode: AndroidScanMode.lowLatency,
      );
      _addLog('Scan started successfully');
    } catch (e) {
      _addLog('Scan Error: $e');
      setState(() => _isScanning = false);
    }
  }

  Future<void> _stopScan() async {
    _addLog('Stopping scan...');
    await FlutterBluePlus.stopScan();
    setState(() => _isScanning = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('BLE Barebone Test'),
        backgroundColor: Colors.blueGrey.shade900,
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            color: _adapterState == BluetoothAdapterState.on ? Colors.green.withOpacity(0.1) : Colors.red.withOpacity(0.1),
            child: Row(
              children: [
                Icon(
                  Icons.bluetooth,
                  color: _adapterState == BluetoothAdapterState.on ? Colors.greenAccent : Colors.redAccent,
                ),
                const SizedBox(width: 12),
                Text(
                  'Adapter: ${_adapterState.toString().split('.').last}',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Wrap(
              spacing: 8,
              children: [
                ElevatedButton(onPressed: _requestPermissions, child: const Text('Perms')),
                ElevatedButton(
                  onPressed: _isScanning ? null : _startScan,
                  child: const Text('Start (15s)'),
                ),
                ElevatedButton(
                  onPressed: !_isScanning ? null : _stopScan,
                  child: const Text('Stop'),
                ),
                ElevatedButton(
                  onPressed: () => setState(() => _log = ''),
                  child: const Text('Clear Log'),
                ),
              ],
            ),
          ),
          const Divider(color: Colors.white24),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text('LOG', style: TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold)),
            ),
          ),
          Container(
            height: 120,
            width: double.infinity,
            margin: const EdgeInsets.symmetric(horizontal: 16),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.05),
              borderRadius: BorderRadius.circular(8),
            ),
            child: SingleChildScrollView(
              child: Text(
                _log.isEmpty ? 'No logs yet.' : _log,
                style: const TextStyle(color: Colors.white70, fontSize: 10, fontFamily: 'monospace'),
              ),
            ),
          ),
          const Divider(color: Colors.white24),
          Expanded(
            child: Consumer<AppState>(
              builder: (context, state, _) {
                final query = state.query.toLowerCase();
                return _scanResults.isEmpty
                    ? Center(
                        child: Text(
                          _isScanning ? 'Scanning...' : 'No results. Click Start.',
                          style: const TextStyle(color: Colors.white38),
                        ),
                      )
                    : ListView.builder(
                        itemCount: _scanResults.length,
                        itemBuilder: (context, index) {
                          final r = _scanResults[index];
                          final name = r.advertisementData.advName.isEmpty
                              ? (r.device.platformName.isEmpty ? '[unnamed]' : r.device.platformName)
                              : r.advertisementData.advName;
                          
                          final isMatch = query.isNotEmpty && name.toLowerCase().contains(query);

                          return Container(
                            color: isMatch ? Colors.blueAccent.withOpacity(0.15) : null,
                            child: ListTile(
                              dense: true,
                              title: Text(
                                name, 
                                style: TextStyle(
                                  color: isMatch ? Colors.blueAccent : Colors.white, 
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              subtitle: Text(r.device.remoteId.str, style: const TextStyle(color: Colors.white54, fontSize: 10)),
                              trailing: Text('${r.rssi} dBm', style: const TextStyle(color: Colors.blueAccent)),
                            ),
                          );
                        },
                      );
              },
            ),
          ),
        ],
      ),
    );
  }
}
