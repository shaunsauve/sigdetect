import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_html/flutter_html.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/scanned_device.dart';
import '../main.dart' show appVersion, appBuild;
import '../state/app_state.dart';
import 'widgets/device_tile.dart';
import 'ble_test_screen.dart';

class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  final _queryController = TextEditingController();
  final _wifiQueryController = TextEditingController();
  final _bleQueryController = TextEditingController();
  bool _startupDialogChecked = false;
  Timer? _ageTimer;

  @override
  void initState() {
    super.initState();
    final state = context.read<AppState>();
    _queryController.text = state.query;
    _wifiQueryController.text = state.wifiQuery;
    _bleQueryController.text = state.bleQuery;
  }

  @override
  void dispose() {
    _ageTimer?.cancel();
    _queryController.dispose();
    _wifiQueryController.dispose();
    _bleQueryController.dispose();
    super.dispose();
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
      icon: const Icon(Icons.help_outline, size: 14, color: Colors.blueAccent),
      onPressed: () => _showHelp(context, title, content),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      constraints: const BoxConstraints(),
    );
  }

  void _ensureAgeTimer(bool scanning) {
    if (scanning && _ageTimer == null) {
      _ageTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    } else if (!scanning && _ageTimer != null) {
      _ageTimer!.cancel();
      _ageTimer = null;
    }
  }

  List<Widget> _headerActions(AppState state) {
    return [
      IconButton(
        icon: Icon(state.speakerEnabled ? Icons.volume_up : Icons.volume_off, color: Colors.white70),
        onPressed: state.toggleSpeaker,
      ),
      IconButton(
        icon: const Icon(Icons.help_outline, color: Colors.white70),
        onPressed: () => _showAboutDialog(context),
      ),
      IconButton(
        icon: const Icon(Icons.settings, color: Colors.white70),
        onPressed: () => _showConfig(context),
      ),
      const SizedBox(width: 8),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    _ensureAgeTimer(state.scanning);

    if (state.scanning) {
      return GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragEnd: (details) {
          if (details.primaryVelocity == null) return;
          if (details.primaryVelocity! < 0) {
            if (state.appMode == AppMode.basic) {
              if (state.proximityEnabled) state.setAppMode(AppMode.metalDetector);
              else state.stopScan();
            } else state.stopScan();
          } else if (details.primaryVelocity! > 0) {
            if (state.appMode == AppMode.metalDetector) {
              if (state.basicEnabled) state.setAppMode(AppMode.basic);
              else state.stopScan();
            } else state.stopScan();
          }
        },
        child: state.appMode == AppMode.basic ? _buildBasicResults(state) : _buildProximityResults(state),
      );
    }

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragEnd: (details) {
        if (details.primaryVelocity != null && details.primaryVelocity! < 0) {
          final canStart = state.useSeparateQueries 
              ? (state.wifiQuery.isNotEmpty || state.bleQuery.isNotEmpty)
              : state.query.isNotEmpty;
          if (canStart) {
            if (state.basicEnabled) state.setAppMode(AppMode.basic);
            else if (state.proximityEnabled) state.setAppMode(AppMode.metalDetector);
            state.startScan();
          }
        }
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        extendBodyBehindAppBar: true,
        appBar: AppBar(backgroundColor: Colors.transparent, elevation: 0, actions: _headerActions(state)),
        body: SafeArea(
          child: Stack(
            children: [
              Align(
                alignment: const Alignment(0, -0.05),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildPillContainer(
                      child: InkWell(
                        onTap: () {
                           final canStart = state.useSeparateQueries 
                              ? (state.wifiQuery.isNotEmpty || state.bleQuery.isNotEmpty)
                              : state.query.isNotEmpty;
                           if (canStart) {
                             if (state.basicEnabled) state.setAppMode(AppMode.basic);
                             else if (state.proximityEnabled) state.setAppMode(AppMode.metalDetector);
                             state.startScan();
                           }
                        },
                        borderRadius: BorderRadius.circular(32),
                        child: const Center(child: Text('Start', style: TextStyle(fontSize: 24, color: Colors.white))),
                      ),
                      isDisabled: !(state.basicEnabled || state.proximityEnabled),
                    ),
                    const SizedBox(height: 16),
                    const Text('Swipe left or press Start to begin', style: TextStyle(color: Colors.white38, fontSize: 12)),
                    if (state.error != null) _buildErrorDisplay(state),
                  ],
                ),
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: GestureDetector(
                    onLongPress: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BleTestScreen())),
                    child: Text('v$appVersion (b$appBuild)', style: const TextStyle(color: Colors.white38, fontSize: 12, letterSpacing: 0.5)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPillContainer({required Widget child, bool isDisabled = false}) {
    return Container(
      width: 220, height: 64,
      decoration: BoxDecoration(
        color: isDisabled ? const Color(0xFF1A1A1A) : const Color(0xFF333333),
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: Colors.black, width: 2),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.5), blurRadius: 8, offset: const Offset(0, 4))],
      ),
      child: ClipRRect(borderRadius: BorderRadius.circular(32), child: child),
    );
  }

  Widget _buildErrorDisplay(AppState state) {
    return Container(
      margin: const EdgeInsets.only(top: 24),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.red.withOpacity(0.1), borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.red.withOpacity(0.3))),
      child: Column(children: [Row(children: [const Icon(Icons.error_outline, color: Colors.redAccent, size: 20), const SizedBox(width: 8), Expanded(child: Text(state.error!, style: const TextStyle(color: Colors.redAccent, fontSize: 14)))]), if (state.error!.contains('Settings')) Padding(padding: const EdgeInsets.only(top: 12), child: TextButton.icon(onPressed: () => openAppSettings(), icon: const Icon(Icons.settings, size: 16), label: const Text('Open Settings'), style: TextButton.styleFrom(foregroundColor: Colors.redAccent)))]),
    );
  }

  void _showAboutDialog(BuildContext context) {
    final state = context.read<AppState>();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        title: const Text('sigdetect', style: TextStyle(color: Colors.white)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.radar, size: 64, color: Colors.blueAccent),
              const SizedBox(height: 24),
              const Text('Made with ❤️ by', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, fontSize: 16)),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('Snow Creek Software', style: TextStyle(color: Colors.white70, fontSize: 16)),
                  IconButton(
                    icon: const Icon(Icons.open_in_new, size: 16, color: Colors.blueAccent),
                    onPressed: () => launchUrl(Uri.parse('https://snowcreeksoftware.com'), mode: LaunchMode.externalApplication),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text('v$appVersion (build $appBuild)', style: const TextStyle(color: Colors.white38, fontSize: 12)),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
        ],
      ),
    );
  }

  void _showConfig(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1A1A1A),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom, left: 16, right: 16, top: 8),
            child: Consumer<AppState>(
              builder: (context, state, _) {
                if (!_queryController.selection.isValid) _queryController.text = state.query;
                if (!_wifiQueryController.selection.isValid) _wifiQueryController.text = state.wifiQuery;
                if (!_bleQueryController.selection.isValid) _bleQueryController.text = state.bleQuery;

                final buttonStyle = ButtonStyle(
                  backgroundColor: WidgetStateProperty.resolveWith<Color?>((states) {
                    if (states.contains(WidgetState.selected)) return Colors.blueAccent;
                    return Colors.white10;
                  }),
                  foregroundColor: WidgetStateProperty.resolveWith<Color?>((states) {
                    if (states.contains(WidgetState.selected)) return Colors.white;
                    return Colors.white70;
                  }),
                  side: WidgetStateProperty.all(const BorderSide(color: Colors.white10)),
                  padding: WidgetStateProperty.all(const EdgeInsets.symmetric(horizontal: 8)),
                );

                return SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(child: Container(width: 40, height: 4, margin: const EdgeInsets.only(bottom: 8), decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)))),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(children: [const Text('Configuration', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)), _helpBtn(context, 'Config', 'Global settings for Basic and Proximity modes.')]),
                          TextButton(onPressed: () => state.resetToDefaults(), child: const Text('Clear', style: TextStyle(color: Colors.redAccent, fontSize: 13))),
                        ],
                      ),
                      if (!state.useSeparateQueries)
                        _buildHistoryField(controller: _queryController, hint: 'Substring...', history: state.combinedHistory, onChanged: (v) => state.setQuery(v))
                      else ...[
                        _buildHistoryField(controller: _wifiQueryController, hint: 'WiFi Substring...', history: state.wifiHistory, onChanged: (v) => state.setWifiQuery(v)),
                        const SizedBox(height: 4),
                        _buildHistoryField(controller: _bleQueryController, hint: 'BLE Substring...', history: state.bleHistory, onChanged: (v) => state.setBleQuery(v)),
                      ],
                      const SizedBox(height: 8),
                      // Toggles Grid
                      Wrap(
                        spacing: 16,
                        runSpacing: 0,
                        children: [
                          _compactToggle(context, 'Separate Queries', state.useSeparateQueries, (v) => state.setUseSeparateQueries(v), 'Use different search strings for WiFi and BLE.'),
                          _compactToggle(context, 'Show Filter', state.showFilterInBasic, (v) => state.setShowFilterInBasic(v), 'Show the search string inside Basic mode panels.'),
                          _compactToggle(context, 'Keep Awake', state.keepScreenOn, (v) => state.setKeepScreenOn(v), 'Prevent screen dimming during active scans.'),
                          _compactToggle(context, 'Counters', state.showCounters, (v) => state.setShowCounters(v), 'Show LAST/NEXT refresh timers.'),
                        ],
                      ),
                      const SizedBox(height: 8),
                      // Modes Row
                      Row(
                        children: [
                          const Text('Modes', style: TextStyle(color: Colors.white70, fontSize: 13)),
                          _helpBtn(context, 'Modes', 'Enable modes for carousel swiping.'),
                          const Spacer(),
                          FilterChip(
                            label: const Text('Basic', style: TextStyle(fontSize: 11)),
                            selected: state.basicEnabled,
                            onSelected: (v) => state.setBasicEnabled(v),
                            selectedColor: Colors.blueAccent,
                            checkmarkColor: Colors.white,
                            labelStyle: TextStyle(color: state.basicEnabled ? Colors.white : Colors.white70),
                            backgroundColor: Colors.white10,
                            padding: EdgeInsets.zero,
                            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          const SizedBox(width: 4),
                          FilterChip(
                            label: const Text('Proximity', style: TextStyle(fontSize: 11)),
                            selected: state.proximityEnabled,
                            onSelected: (v) => state.setProximityEnabled(v),
                            selectedColor: Colors.blueAccent,
                            checkmarkColor: Colors.white,
                            labelStyle: TextStyle(color: state.proximityEnabled ? Colors.white : Colors.white70),
                            backgroundColor: Colors.white10,
                            padding: EdgeInsets.zero,
                            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      // Scan For Row
                      Row(
                        children: [
                          const Text('Scan For', style: TextStyle(color: Colors.white70, fontSize: 13)),
                          const Spacer(),
                          SizedBox(
                            height: 28,
                            child: SegmentedButton<ScanType>(
                              segments: const [ButtonSegment(value: ScanType.both, label: Text('Both', style: TextStyle(fontSize: 10))), ButtonSegment(value: ScanType.ble, label: Text('BLE', style: TextStyle(fontSize: 10))), ButtonSegment(value: ScanType.wifi, label: Text('WiFi', style: TextStyle(fontSize: 10)))],
                              selected: {state.scanType},
                              onSelectionChanged: (newSelection) => state.setScanType(newSelection.first),
                              style: buttonStyle,
                              showSelectedIcon: false,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      // Grace Period Row
                      Row(
                        children: [
                          Text('Grace: ${state.bleGracePeriod}s', style: const TextStyle(color: Colors.white70, fontSize: 13)),
                          _helpBtn(context, 'Grace Period', 'Seconds to keep device in memory after a miss.'),
                          Expanded(
                            child: Slider(
                              value: state.bleGracePeriod.toDouble(), 
                              min: 0, max: 10, divisions: 10, 
                              activeColor: Colors.blueAccent, 
                              onChanged: (v) => state.setBleGracePeriod(v.round())
                            ),
                          ),
                        ],
                      ),
                      const Divider(color: Colors.white10, height: 16),
                      // Help Row
                      const Text('Help Topics', style: TextStyle(color: Colors.white38, fontSize: 11, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              icon: const Icon(Icons.wifi, size: 14),
                              label: const Text('WiFi Optimization', style: TextStyle(fontSize: 11)),
                              style: OutlinedButton.styleFrom(foregroundColor: Colors.white70, side: const BorderSide(color: Colors.white10), padding: const EdgeInsets.symmetric(vertical: 8)),
                              onPressed: () => _showHelp(context, 'WiFi Optimization', '''Android limits WiFi scans to once every 30 seconds by default. To enable real-time detection:

1. Enable Developer Options: Go to Settings -> About Phone -> Tap "Build Number" 7 times.
2. Search Settings for "WiFi scan throttling".
3. Turn this setting OFF.

Common locations:
• Samsung: Settings -> Developer Options -> Networking
• Pixel/Stock: Settings -> System -> Developer Options -> Networking'''),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              icon: const Icon(Icons.bluetooth, size: 14),
                              label: const Text('BLE Detection', style: TextStyle(fontSize: 11)),
                              style: OutlinedButton.styleFrom(foregroundColor: Colors.white70, side: const BorderSide(color: Colors.white10), padding: const EdgeInsets.symmetric(vertical: 8)),
                              onPressed: () => _showHelp(context, 'BLE Detection', '''Bluetooth devices do not send signals constantly. They "advertise" at fixed intervals (usually 100ms to 2s).

Why devices disappear:
• Cycle Miss: The hardware scan finished exactly between advertisement packets.
• OS Sleep: Android sometimes puts the Bluetooth chip in a low-power state.
• Grace Period: Adjust the "Grace Period" slider below to keep devices in the list longer after a miss.'''),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _compactToggle(BuildContext context, String label, bool value, Function(bool) onChanged, String help) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
        _helpBtn(context, label, help),
        Transform.scale(scale: 0.7, child: Switch(value: value, onChanged: (v) => onChanged(v), activeColor: Colors.blueAccent)),
      ],
    );
  }

  Widget _buildHistoryField({required TextEditingController controller, required String hint, required List<String> history, required Function(String) onChanged}) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: controller,
            onChanged: (v) => onChanged(v.trim()),
            style: const TextStyle(color: Colors.white, fontSize: 14),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: const TextStyle(color: Colors.white38),
              filled: true,
              fillColor: Colors.white10,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              suffixIcon: controller.text.isNotEmpty 
                ? IconButton(icon: const Icon(Icons.clear, size: 16, color: Colors.white38), onPressed: () { controller.clear(); onChanged(''); })
                : null,
            ),
          ),
        ),
        if (history.isNotEmpty) ...[
          const SizedBox(width: 4),
          PopupMenuButton<String>(
            icon: const Icon(Icons.history, color: Colors.blueAccent, size: 20),
            color: const Color(0xFF2A2A2A),
            onSelected: (value) { controller.text = value; onChanged(value); },
            itemBuilder: (context) => history.map((s) => PopupMenuItem(value: s, child: Text(s, style: const TextStyle(color: Colors.white70)))).toList(),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
        ],
      ],
    );
  }

  Widget _scanHeader(AppState state) {
    if (state.appMode != AppMode.metalDetector) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(color: Colors.black.withOpacity(0.7), borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.white10)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildFilterLine(label: 'WiFi', query: state.useSeparateQueries ? state.wifiQuery : state.query, matched: state.wifiMatchedCount, total: state.wifiTotalCount),
          const SizedBox(height: 4),
          _buildFilterLine(label: 'BLE ', query: state.useSeparateQueries ? state.bleQuery : state.query, matched: state.bleMatchedCount, total: state.bleTotalCount),
        ],
      ),
    );
  }

  Widget _buildFilterLine({required String label, required String query, required int matched, required int total, bool isBasicMode = false}) {
    final countStyle = const TextStyle(color: Colors.white38, fontSize: 11, fontWeight: FontWeight.w500);
    if (isBasicMode) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(color: Colors.black.withOpacity(0.1), borderRadius: BorderRadius.circular(4)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('"$query" ', style: const TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.bold)),
            Text(' ($matched/$total)', style: countStyle),
          ],
        ),
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('$label: ', style: const TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold, fontFamily: 'monospace')),
        Text('"$query" ', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
        Text(' ($matched/$total devices)', style: countStyle),
      ],
    );
  }

  Widget _buildBasicResults(AppState state) {
    final wifiActive = state.scanType == ScanType.wifi || state.scanType == ScanType.both;
    final bleActive = state.scanType == ScanType.ble || state.scanType == ScanType.both;
    return Scaffold(
      backgroundColor: Colors.black,
      extendBodyBehindAppBar: true,
      appBar: AppBar(backgroundColor: Colors.transparent, elevation: 0, actions: _headerActions(state)),
      body: Stack(
        children: [
          Column(
            children: [
              Expanded(child: _buildStatusSection(label: 'Wifi', passed: state.wifiPassed, active: wifiActive, lastMatchAt: state.wifiLastMatchAt, cycleStartAt: state.wifiCycleStartAt, cycleDuration: Duration(seconds: state.wifiCycleDuration), history: state.wifiUpdateHistory)),
              const Divider(height: 2, color: Colors.black, thickness: 2),
              Expanded(child: _buildStatusSection(label: 'Bluetooth', passed: state.blePassed, active: bleActive, lastMatchAt: state.bleLastMatchAt, cycleStartAt: state.bleCycleStartAt, cycleDuration: Duration(seconds: state.bleCycleDuration), history: state.bleUpdateHistory)),
            ],
          ),
          SafeArea(
            child: Align(
              alignment: const Alignment(0, -0.05),
              child: _buildPillContainer(
                child: Row(
                  children: [
                    Expanded(child: InkWell(onTap: () => state.stopScan(), child: const Center(child: Icon(Icons.arrow_back, color: Colors.white, size: 24)))),
                    Container(width: 1, color: Colors.white10),
                    Expanded(child: InkWell(onTap: () => state.softRestart(), child: Container(color: Colors.white.withOpacity(0.05), child: Center(child: SonarGlyph(isActive: state.scanning))))),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProximityResults(AppState state) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black, title: _scanHeader(state), actions: _headerActions(state)),
      body: Column(
        children: [
          Expanded(
            child: state.matchedDevices.isEmpty
                ? const Center(child: Column(mainAxisSize: MainAxisSize.min, children: [CircularProgressIndicator(color: Colors.white54), SizedBox(height: 24), Text('Finding Signal...', style: TextStyle(color: Colors.white54, fontSize: 18))]))
                : ListView.builder(padding: const EdgeInsets.all(16), itemCount: state.matchedDevices.length, itemBuilder: (context, index) => DeviceTile(device: state.matchedDevices[index])),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 48),
            child: SizedBox(width: double.infinity, child: OutlinedButton.icon(style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white24), padding: const EdgeInsets.symmetric(vertical: 16), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))), onPressed: () => state.stopScan(), icon: const Icon(Icons.stop), label: const Text('Stop Tracking', style: TextStyle(fontSize: 16)))),
          ),
        ],
      ),
    );
  }

  void _showHistoryDialog(BuildContext context, String label, int expected, List<ScanUpdate> history) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        title: Text('$label Statistics', style: const TextStyle(color: Colors.white, fontSize: 18)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Expected Interval: ${expected}s', style: const TextStyle(color: Colors.blueAccent, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            const Text('Last 5 Updates:', style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold)),
            const Divider(color: Colors.white10),
            ...history.map((upd) {
              final ago = DateTime.now().difference(upd.timestamp).inSeconds;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('${ago}s ago', style: const TextStyle(color: Colors.white54, fontSize: 13)),
                    Text('${upd.matched}/${upd.total} matches', style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold)),
                  ],
                ),
              );
            }).toList(),
            if (history.isEmpty) const Text('No updates yet.', style: TextStyle(color: Colors.white24, fontSize: 13)),
          ],
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close'))],
      ),
    );
  }

  Widget _buildStatusSection({required String label, required bool passed, required bool active, DateTime? lastMatchAt, DateTime? cycleStartAt, Duration? cycleDuration, required List<ScanUpdate> history}) {
    if (!active) return Container(color: Colors.grey.shade900);
    final state = Provider.of<AppState>(context, listen: false);
    final color = passed ? Colors.green : Colors.red;
    final matched = label == 'Wifi' ? state.wifiMatchedCount : state.bleMatchedCount;
    final total = label == 'Wifi' ? state.wifiTotalCount : state.bleTotalCount;
    final query = state.useSeparateQueries ? (label == 'Wifi' ? state.wifiQuery : state.bleQuery) : state.query;

    return Container(
      width: double.infinity,
      color: color,
      child: Stack(
        children: [
          Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(passed ? 'Pass' : 'Fail', style: const TextStyle(fontSize: 64, fontWeight: FontWeight.bold, color: Colors.white)),
                Text(label, style: const TextStyle(fontSize: 24, color: Colors.white70)),
                if (state.showFilterInBasic) ...[
                  const SizedBox(height: 8),
                  _buildFilterLine(label: label, query: query, matched: matched, total: total, isBasicMode: true),
                ],
              ],
            ),
          ),
          if (state.showCounters && lastMatchAt != null && cycleStartAt != null && cycleDuration != null)
            Positioned(
              top: 48, 
              left: 16, 
              child: GestureDetector(
                onTap: () => _showHistoryDialog(context, label, cycleDuration.inSeconds, history),
                child: ScanTimingPanel(lastUpdate: lastMatchAt, cycleStartAt: cycleStartAt, cycleDuration: cycleDuration)
              ),
            ),
        ],
      ),
    );
  }
}

class ScanTimingPanel extends StatefulWidget {
  final DateTime lastUpdate;
  final DateTime cycleStartAt;
  final Duration cycleDuration;
  const ScanTimingPanel({super.key, required this.lastUpdate, required this.cycleStartAt, required this.cycleDuration});
  @override
  State<ScanTimingPanel> createState() => _ScanTimingPanelState();
}

class _ScanTimingPanelState extends State<ScanTimingPanel> with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;
  DateTime? _prevUpdate;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _prevUpdate = widget.lastUpdate;
    _pulseController = AnimationController(vsync: this, duration: const Duration(milliseconds: 600));
    _pulseAnimation = CurvedAnimation(parent: _pulseController, curve: Curves.easeOut);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) { if (mounted) setState(() {}); });
  }

  @override
  void didUpdateWidget(ScanTimingPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.lastUpdate != _prevUpdate) {
      _prevUpdate = widget.lastUpdate;
      _pulseController.forward(from: 0.0);
    }
  }

  @override
  void dispose() { _timer?.cancel(); _pulseController.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final elapsedSinceMatch = DateTime.now().difference(widget.lastUpdate).inSeconds;
    final elapsedInCycle = DateTime.now().difference(widget.cycleStartAt).inSeconds;
    final cycleSecs = widget.cycleDuration.inSeconds;
    final remaining = (cycleSecs - (elapsedInCycle % (cycleSecs > 0 ? cycleSecs : 1))).clamp(0, 999);
    final nextText = remaining < 1 ? '<1s' : '~${remaining}s';

    return Container(
      decoration: BoxDecoration(color: Colors.black.withOpacity(0.4), borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.white10)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedBuilder(
            animation: _pulseAnimation,
            builder: (context, child) => Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6), decoration: BoxDecoration(color: Colors.white.withOpacity(0.1 + (0.3 * (1.0 - _pulseAnimation.value))), borderRadius: const BorderRadius.horizontal(left: Radius.circular(7))), child: child),
            child: Column(children: [const Text('LAST', style: TextStyle(color: Colors.white38, fontSize: 7, fontWeight: FontWeight.bold)), Text('${elapsedSinceMatch}s', style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold))]),
          ),
          Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6), child: Column(children: [const Text('NEXT', style: TextStyle(color: Colors.white38, fontSize: 7, fontWeight: FontWeight.bold)), Text(nextText, style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold))])),
        ],
      ),
    );
  }
}

class SonarGlyph extends StatefulWidget {
  final bool isActive;
  const SonarGlyph({super.key, required this.isActive});
  @override
  State<SonarGlyph> createState() => _SonarGlyphState();
}

class _SonarGlyphState extends State<SonarGlyph> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));
    if (widget.isActive) _controller.repeat();
  }
  @override
  void didUpdateWidget(SonarGlyph oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive != oldWidget.isActive) {
      if (widget.isActive) _controller.repeat(); else { _controller.stop(); _controller.reset(); }
    }
  }
  @override
  void dispose() { _controller.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Stack(
          alignment: Alignment.center,
          children: [
            if (widget.isActive)
              ...List.generate(3, (index) {
                final progress = (_controller.value + index / 3) % 1.0;
                return Opacity(opacity: 1.0 - progress, child: Container(width: 30 * progress + 15, height: 30 * progress + 15, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white54, width: 1.0))));
              }),
            if (widget.isActive)
              RotationTransition(turns: _controller, child: Container(width: 44, height: 44, decoration: BoxDecoration(shape: BoxShape.circle, gradient: SweepGradient(colors: [Colors.blueAccent.withOpacity(0.0), Colors.blueAccent.withOpacity(0.4), Colors.blueAccent.withOpacity(0.0)], stops: const [0.0, 0.5, 1.0])))),
            Icon(Icons.radar, color: widget.isActive ? Colors.blueAccent : Colors.white70, size: 18, shadows: widget.isActive ? [Shadow(color: Colors.blueAccent.withOpacity(0.5), blurRadius: 10)] : null),
          ],
        );
      },
    );
  }
}
