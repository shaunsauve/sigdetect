import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/scanned_device.dart';
import '../main.dart' show appVersion, appBuild;
import '../state/app_state.dart';
import 'announcement_dialog.dart';
import 'widgets/device_tile.dart';

class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  final _queryController = TextEditingController();
  final _wifiQueryController = TextEditingController();
  final _bleQueryController = TextEditingController();

  // WHY a focus node each: when the sheet opens because the user pressed Start
  // with no name entered, that field has to take the caret so the keyboard
  // comes up over the thing they are missing.
  final _queryFocus = FocusNode();
  final _wifiQueryFocus = FocusNode();
  final _bleQueryFocus = FocusNode();
  Timer? _ageTimer;

  /// WHY a flag: the announcement and the consent prompt are both modal, and
  /// two of them may not be on screen at once.
  bool _announcementDialogOpen = false;

  /// WHY a flag: a build may ask for the announcement check several times
  /// before the frame is done, and only one check may be scheduled.
  bool _announcementCheckScheduled = false;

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

  /// WHY a post-frame callback: the announcement arrives from the network
  /// after the screen is up, and a dialog may only be opened once the frame
  /// that announced it has been built.
  void _scheduleAnnouncementCheck(AppState state) {
    if (_announcementCheckScheduled) return;
    _announcementCheckScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _announcementCheckScheduled = false;
      if (!mounted) return;
      unawaited(_presentAnnouncement(state));
    });
  }

  /// Shows what the server has sent: first the announcement that has not been
  /// seen yet, then the first-run consent prompt.
  ///
  /// WHY the loop: a fetch that lands while a prompt is open still owes a
  /// display, and the loop picks it up without a second entry point.
  Future<void> _presentAnnouncement(AppState state) async {
    if (!mounted || _announcementDialogOpen) return;
    _announcementDialogOpen = true;
    try {
      while (mounted) {
        final pending = state.announcement;
        if (pending != null) {
          await showAnnouncementDialog(context, pending);
          if (!mounted) return;
          // WHY here: the dismissal is what marks the announcement as seen,
          // and the date it is marked with is the server's own date.
          state.dismissAnnouncement();
          continue;
        }
        if (state.needsAnalyticsConsent) {
          final agreed = await showAnalyticsConsentDialog(
            context,
            initialValue: state.analyticsOptIn,
          );
          if (!mounted) return;
          if (agreed == null) {
            // WHY: a dismissed prompt is an answer, not a postponement. The
            // value in force until the user answers is the refusal, so the
            // refusal is what gets recorded. Asking again next launch was
            // considered and rejected: the prompt rides on a panel that is
            // already appearing, so deferring it either never returns or
            // becomes a per-launch nag.
            state.markConsentAsked();
            return;
          }
          state.setAnalyticsOptIn(agreed);
          continue;
        }
        return;
      }
    } finally {
      _announcementDialogOpen = false;
    }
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
      padding: const EdgeInsets.only(left: 4),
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
        onPressed: () => _showHelpDialog(context),
      ),
      if (state.showConfigIcon)
        IconButton(
          icon: const Icon(Icons.settings, color: Colors.white70),
          onPressed: () => _showConfig(context),
        ),
      const SizedBox(width: 8),
    ];
  }

  /// Can the app start scanning as things stand?
  ///
  /// WHY one place: the button, the swipe and the hint all have to agree, or
  /// the button looks live and does nothing — which is the bug this replaces.
  /// An empty query matches nothing (MatchEngine returns an empty result for
  /// it), so a name really is required before a scan is worth starting.
  bool _canStart(AppState state) => state.useSeparateQueries
      ? (state.wifiQuery.isNotEmpty || state.bleQuery.isNotEmpty)
      : state.query.isNotEmpty;

  /// Starts a scan in the mode the user has enabled.
  void _startScanning(AppState state) {
    if (state.basicEnabled) state.setAppMode(AppMode.basic);
    else if (state.proximityEnabled) state.setAppMode(AppMode.metalDetector);
    state.startScan();
  }

  /// Takes the user to the one field they are missing, and then honours the
  /// start they asked for.
  ///
  /// WHY: tapping a button that does nothing is the defect. The name field
  /// lives in the configuration sheet, so the sheet is where the user has to
  /// go — and it opens with that field focused and the keyboard up, so the
  /// next thing they see is the thing they need. Pressing Done on the keyboard
  /// closes the sheet and starts the scan.
  Future<void> _promptForName(BuildContext context, AppState state) async {
    final start = await _showConfig(context, forStart: true);
    if (start && _canStart(state)) _startScanning(state);
  }

  void _handleSwipe(AppState state, double velocity) {
    if (velocity < 0) { // Swipe Left (Forward)
      if (!state.scanning) {
        if (_canStart(state)) {
          _startScanning(state);
        } else {
          // WHY the same door as the button: a swipe that does nothing is the
          // same defect as a button that does nothing.
          _promptForName(context, state);
        }
      } else {
        // Forward from basic to proximity if enabled; otherwise dead end
        if (state.appMode == AppMode.basic && state.proximityEnabled) {
          state.setAppMode(AppMode.metalDetector);
        }
        // From proximity: do nothing (end of carousel)
      }
    } else if (velocity > 0) { // Swipe Right (Backward)
      if (state.scanning) {
        if (state.appMode == AppMode.metalDetector) {
          if (state.basicEnabled) state.setAppMode(AppMode.basic);
          else state.stopScan();
        } else state.stopScan();
      }
    }
  }

  Future<void> _saveConfig(AppState state) async {
    final config = state.exportConfig();
    final jsonStr = const JsonEncoder.withIndent('  ').convert(config);
    final file = File('${Directory.systemTemp.path}/sigdetect-config.json');
    await file.writeAsString(jsonStr);
    await Share.shareXFiles([XFile(file.path)], subject: 'sigdetect config');
  }

  Future<void> _loadConfig(AppState state) async {
    try {
      final result = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['json']);
      if (result == null || result.files.single.path == null) return;
      final file = File(result.files.single.path!);
      final config = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      state.importConfig(config);
      _queryController.text = state.query;
      _wifiQueryController.text = state.wifiQuery;
      _bleQueryController.text = state.bleQuery;
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Load failed: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    _ensureAgeTimer(state.scanning);
    // WHY every build: the announcement arrives from the network and the
    // consent prompt is owed on first run — neither is something the screen
    // can wait to be told about.
    _scheduleAnnouncementCheck(state);

    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragEnd: (details) {
          if (details.primaryVelocity != null) _handleSwipe(state, details.primaryVelocity!);
        },
        child: Stack(
          children: [
            // Screen Content
            if (!state.scanning) _buildStartScreen(state)
            else if (state.appMode == AppMode.basic) _buildBasicResults(state)
            else _buildProximityResults(state),

            // Constant Header (Absolute Placement)
            SafeArea(
              child: Align(
                alignment: Alignment.topRight,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: Row(mainAxisSize: MainAxisSize.min, children: _headerActions(state)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStartScreen(AppState state) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Align(
          alignment: const Alignment(0, -0.05),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildPillContainer(
                child: InkWell(
                  onTap: () {
                     if (_canStart(state)) {
                       _startScanning(state);
                     } else {
                       // WHY: the button used to check the same condition and
                       // simply do nothing when it was false. On a fresh install
                       // the query is empty, so the first thing a new user did —
                       // tap Start, or swipe — did nothing at all, with no
                       // message. Now it takes them to the field they need.
                       _promptForName(context, state);
                     }
                  },
                  borderRadius: BorderRadius.circular(32),
                  child: const Center(child: Text('Start', style: TextStyle(fontSize: 24, color: Colors.white))),
                ),
                isDisabled: !(state.basicEnabled || state.proximityEnabled),
              ),
              const SizedBox(height: 16),
              // WHY the hint changes: "Swipe or press Start to begin" was a
              // promise the app could not keep until a name had been typed.
              Text(
                _canStart(state)
                    ? 'Swipe or press Start to begin'
                    : 'Enter a device name to begin',
                style: const TextStyle(color: Colors.white38, fontSize: 12),
              ),
              if (state.error != null) _buildErrorDisplay(state),
            ],
          ),
        ),
        Positioned(
          bottom: 0,
          left: 0,
          right: 0,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Center(
                child: Text('v$appVersion (b$appBuild)', style: const TextStyle(color: Colors.white38, fontSize: 12, letterSpacing: 0.5)),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBasicResults(AppState state) {
    final wifiActive = state.scanType == ScanType.wifi || state.scanType == ScanType.both;
    return Stack(
      children: [
        Column(
          children: [
            Expanded(flex: 475, child: _buildStatusSection(label: 'Wifi', passed: state.wifiPassed, active: wifiActive, hardwareOff: !state.isWifiOn, lastMatchAt: state.wifiLastMatchAt, cycleStartAt: state.wifiCycleStartAt, cycleDuration: Duration(milliseconds: state.wifiCycleDurationMs), history: state.wifiUpdateHistory)),
            const Divider(height: 2, color: Colors.black, thickness: 2),
            Expanded(flex: 525, child: _buildStatusSection(label: 'Bluetooth', passed: state.blePassed, active: state.scanType == ScanType.ble || state.scanType == ScanType.both, hardwareOff: !state.isBluetoothOn, lastMatchAt: state.bleLastMatchAt, cycleStartAt: state.bleCycleStartAt, cycleDuration: Duration(milliseconds: state.bleCycleDurationMs), history: state.bleUpdateHistory)),
          ],
        ),
        // WiFi Timing Panel (Absolute placement matching buttons)
        if (state.showCounters && state.wifiLastMatchAt != null && state.wifiCycleStartAt != null && wifiActive)
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.only(left: 16, top: 12),
              child: Align(
                alignment: Alignment.topLeft,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _showHistoryDialog(context, 'Wifi', state.wifiCycleDurationMs, state.wifiUpdateHistory),
                  child: ScanTimingPanel(lastUpdate: state.wifiLastMatchAt!, cycleStartAt: state.wifiCycleStartAt!, cycleDuration: Duration(milliseconds: state.wifiCycleDurationMs)),
                ),
              ),
            ),
          ),
        // Center Control Pill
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
    );
  }

  Widget _buildProximityResults(AppState state) {
    // WHY: Use actual system insets instead of hardcoded pixel values.
    // Status bar height varies (notch, cutout, immersive mode) and
    // nav bar may be gesture-based (0px), 3-button (48px), or absent.
    final systemPadding = MediaQuery.of(context).padding;
    return Stack(
      children: [
        Column(
          children: [
            SizedBox(height: systemPadding.top + kToolbarHeight),
            Expanded(
              child: state.matchedDevices.isEmpty
                  ? const Center(child: Column(mainAxisSize: MainAxisSize.min, children: [CircularProgressIndicator(color: Colors.white54), SizedBox(height: 24), Text('Finding Signal...', style: TextStyle(color: Colors.white54, fontSize: 18))]))
                  : ListView.builder(padding: const EdgeInsets.all(16), itemCount: state.matchedDevices.length, itemBuilder: (context, index) => DeviceTile(device: state.matchedDevices[index])),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(24, 8, 24, systemPadding.bottom + 16),
              child: SizedBox(width: double.infinity, child: OutlinedButton.icon(style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white24), padding: const EdgeInsets.symmetric(vertical: 16), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))), onPressed: () => state.stopScan(), icon: const Icon(Icons.stop), label: const Text('Stop Tracking', style: TextStyle(fontSize: 16)))),
            ),
          ],
        ),
        Positioned(top: 12, left: 16, child: SafeArea(child: _scanHeader(state))),
      ],
    );
  }

  void _showHelpDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) {
        // WHY: the gear can be hidden permanently, so the help dialog is the
        // one affordance that survives its removal and has to carry the way back.
        // WHY watch: the analytics switch below changes the state, and the
        // dialog has to show the new value without being reopened.
        final state = context.watch<AppState>();
        return AlertDialog(
          backgroundColor: const Color(0xFF1A1A1A),
          title: const Text('sigdetect', style: TextStyle(color: Colors.white)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(child: const Icon(Icons.radar, size: 64, color: Colors.blueAccent)),
                const SizedBox(height: 16),
                const Text('Made with ❤️ by', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, fontSize: 14)),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text('Snow Creek Software', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                    IconButton(
                      icon: const Icon(Icons.open_in_new, size: 16, color: Colors.blueAccent),
                      onPressed: () => launchUrl(Uri.parse('https://snowcreeksoftware.com'), mode: LaunchMode.externalApplication),
                    ),
                  ],
                ),
                const Divider(color: Colors.white10, height: 24),
                const Text('Hardware Guides', style: TextStyle(color: Colors.white38, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.0)),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  icon: const Icon(Icons.wifi, size: 16),
                  label: const Text('WiFi Optimization'),
                  style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white10), minimumSize: const Size(double.infinity, 44)),
                  onPressed: () => _showHelp(context, 'WiFi Optimization', '''Android limits WiFi scans to once every 30 seconds by default. To enable real-time detection:

1. Enable Developer Options: Go to Settings -> About Phone -> Tap "Build Number" 7 times.
2. Search Settings for "WiFi scan throttling".
3. Turn this setting OFF.

Common locations:
• Samsung: Settings -> Developer Options -> Networking
• Pixel/Stock: Settings -> System -> Developer Options -> Networking'''),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  icon: const Icon(Icons.bluetooth, size: 16),
                  label: const Text('BLE Detection'),
                  style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white10), minimumSize: const Size(double.infinity, 44)),
                  onPressed: () => _showHelp(context, 'BLE Detection', '''Bluetooth devices do not send signals constantly. They "advertise" at fixed intervals (usually 100ms to 2s).

Why devices disappear:
• Cycle Miss: The hardware scan finished exactly between advertisement packets.
• OS Sleep: Android sometimes puts the Bluetooth chip in a low-power state.
• Grace Period: Adjust the "Grace Period" slider in Settings to keep devices in the list longer after a miss.'''),
                ),
                if (state.lastAnnouncement != null) ...[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.campaign_outlined, size: 16),
                    label: const Text('Announcements'),
                    style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white10), minimumSize: const Size(double.infinity, 44)),
                    onPressed: () {
                      final last = state.lastAnnouncement;
                      Navigator.pop(context);
                      if (last != null) showAnnouncementDialog(context, last);
                    },
                  ),
                ],
                const SizedBox(height: 16),
                const Divider(color: Colors.white10, height: 24),
                const Text('Privacy', style: TextStyle(color: Colors.white38, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.0)),
                SwitchListTile(
                  value: state.analyticsOptIn,
                  onChanged: (value) => state.setAnalyticsOptIn(value),
                  contentPadding: EdgeInsets.zero,
                  activeThumbColor: Colors.blueAccent,
                  title: const Text('Anonymous usage statistics', style: TextStyle(color: Colors.white, fontSize: 14)),
                  subtitle: const Text(
                    'Off by default. Never includes your searches, the devices you scan, or anything that identifies you or your phone.',
                    style: TextStyle(color: Colors.white38, fontSize: 12),
                  ),
                ),
                if (!state.showConfigIcon) ...[
                  const SizedBox(height: 16),
                  const Divider(color: Colors.white10, height: 24),
                  const Text('Settings Icon Hidden', style: TextStyle(color: Colors.white38, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.0)),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.settings, size: 16),
                    label: const Text('Show settings icon'),
                    style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white10), minimumSize: const Size(double.infinity, 44)),
                    onPressed: () {
                      state.setConfigIconVisible(true);
                      Navigator.pop(context);
                    },
                  ),
                ],
                const SizedBox(height: 16),
                Center(child: Text('v$appVersion (build $appBuild)', style: const TextStyle(color: Colors.white38, fontSize: 11))),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
          ],
        );
      },
    );
  }

  /// Opens the configuration sheet.
  ///
  /// [forStart] means the sheet was opened because the user pressed Start (or
  /// swiped) with no name to scan for. In that case the name field takes the
  /// caret, and the sheet returns true when the user is done with it — which
  /// is how the start they asked for actually happens.
  ///
  /// Returns whether the sheet closed with a name entered and was opened for
  /// starting.
  Future<bool> _showConfig(BuildContext context, {bool forStart = false}) async {
    // WHY a flag and not a bare request: the sheet's builder runs again on
    // every state change, and each run would ask for focus again — which
    // would fight the user if they had already moved the caret elsewhere.
    var focusRequested = false;
    final result = await showModalBottomSheet<bool>(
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

                if (forStart && !focusRequested) {
                  focusRequested = true;
                  // WHY after the frame: a focus request before the field is
                  // mounted is dropped, and this is the only moment the field
                  // exists. The keyboard then comes up over the field the user
                  // is missing instead of over the sheet.
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    final FocusNode node;
                    if (state.useSeparateQueries) {
                      node = state.wifiQuery.isEmpty ? _wifiQueryFocus : _bleQueryFocus;
                    } else {
                      node = _queryFocus;
                    }
                    if (!node.hasFocus) node.requestFocus();
                  });
                }

                return SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(child: Container(width: 40, height: 4, margin: const EdgeInsets.only(bottom: 12), decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)))),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(children: [const Text('Configuration', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)), _helpBtn(context, 'Config', 'Global settings for Basic and Proximity modes.')]),
                          Row(mainAxisSize: MainAxisSize.min, children: [
                            TextButton(onPressed: () => _loadConfig(state), child: const Text('Load', style: TextStyle(color: Colors.white54, fontSize: 13))),
                            TextButton(onPressed: () => _saveConfig(state), child: const Text('Save', style: TextStyle(color: Colors.white54, fontSize: 13))),
                            TextButton(onPressed: () => state.resetToDefaults(), child: const Text('Clear', style: TextStyle(color: Colors.redAccent, fontSize: 13))),
                          ]),
                        ],
                      ),
                      if (!state.useSeparateQueries)
                        _buildHistoryField(controller: _queryController, hint: 'Substring...', history: state.combinedHistory, onChanged: (v) => state.setQuery(v), thresholdValue: state.signalThreshold, onThresholdChanged: (v) => state.setSignalThreshold(v), focusNode: _queryFocus, onSubmitted: forStart ? (_) => Navigator.pop(context, true) : null)
                      else ...[
                        _buildHistoryField(controller: _wifiQueryController, hint: 'WiFi Substring...', history: state.wifiHistory, onChanged: (v) => state.setWifiQuery(v), thresholdValue: state.wifiThreshold, onThresholdChanged: (v) => state.setWifiThreshold(v), focusNode: _wifiQueryFocus, onSubmitted: forStart ? (_) => Navigator.pop(context, true) : null),
                        const SizedBox(height: 4),
                        _buildHistoryField(controller: _bleQueryController, hint: 'BLE Substring...', history: state.bleHistory, onChanged: (v) => state.setBleQuery(v), thresholdValue: state.bleThreshold, onThresholdChanged: (v) => state.setBleThreshold(v), focusNode: _bleQueryFocus, onSubmitted: forStart ? (_) => Navigator.pop(context, true) : null),
                      ],
                      const SizedBox(height: 8),
                      _rowToggle(context, 'Separate Queries', state.useSeparateQueries, (v) => state.setUseSeparateQueries(v), 'Use different search strings for WiFi and BLE.'),
                      _rowToggle(context, 'Keep Awake', state.keepScreenOn, (v) => state.setKeepScreenOn(v), 'Prevent screen dimming during active scans.'),
                      _rowToggle(context, 'Show filter in basic mode', state.showFilterInBasic, (v) => state.setShowFilterInBasic(v), 'Show search string in Basic mode.'),
                      _rowToggle(context, 'Show LAST/NEXT counters', state.showCounters, (v) => state.setShowCounters(v), 'Show timing refresh timers.'),
                      _rowToggle(context, 'Default Sound', state.speakerEnabled, (v) => state.setSpeakerEnabled(v), 'Set whether sound is enabled by default.'),
                      _rowToggle(
                        context,
                        'Anonymous usage statistics',
                        state.analyticsOptIn,
                        state.setAnalyticsOptIn,
                        'Ride along with the announcement request: the app version, the platform, and counts of what this install holds. Never your searches, the devices you scan, or anything that identifies you or your phone.',
                      ),
                      _rowToggle(
                        context, 
                        'Hide settings icon', 
                        !state.showConfigIcon, 
                        (v) {
                          if (v) {
                            showDialog(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                backgroundColor: const Color(0xFF1A1A1A),
                                title: const Text('Confirm Hide', style: TextStyle(color: Colors.white)),
                                content: const Text('Warning: This saves the choice and hides the gear icon. You can bring it back from the Help dialog at any time. Are you sure?', style: TextStyle(color: Colors.white70)),
                                actions: [
                                  TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
                                  TextButton(
                                    onPressed: () {
                                      state.setConfigIconVisible(false);
                                      Navigator.pop(ctx);
                                      Navigator.pop(context); 
                                    },
                                    child: const Text('Hide', style: TextStyle(color: Colors.redAccent))
                                  ),
                                ],
                              ),
                            );
                          } else {
                            state.setConfigIconVisible(true);
                          }
                        }, 
                        'Hide gear icon. To bring it back, open Help with the ? button in the header and tap "Show settings icon".'
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Expanded(child: Row(children: [const Text('Modes', style: TextStyle(color: Colors.white70, fontSize: 13)), _helpBtn(context, 'Modes', 'Toggle modes available for carousel swiping.')])),
                          _modeChip(context, 'Basic', state.basicEnabled, (v) => state.setBasicEnabled(v)),
                          const SizedBox(width: 4),
                          _modeChip(context, 'Proximity', state.proximityEnabled, (v) => state.setProximityEnabled(v)),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Expanded(child: Row(children: [const Text('Networks', style: TextStyle(color: Colors.white70, fontSize: 13)), _helpBtn(context, 'Networks', 'Choose networks to scan.')])),
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: SegmentedButton<ScanType>(
                                segments: const [
                                  ButtonSegment(value: ScanType.both, label: Text('Both', style: TextStyle(fontSize: 10))),
                                  ButtonSegment(value: ScanType.ble, label: Text('BLE', style: TextStyle(fontSize: 10))),
                                  ButtonSegment(value: ScanType.wifi, label: Text('WiFi', style: TextStyle(fontSize: 10))),
                                ],
                                selected: {state.scanType},
                                onSelectionChanged: (newSelection) => state.setScanType(newSelection.first),
                                style: ButtonStyle(
                                  padding: WidgetStateProperty.all(const EdgeInsets.symmetric(horizontal: 4)),
                                  backgroundColor: WidgetStateProperty.resolveWith<Color?>((states) {
                                    if (states.contains(WidgetState.selected)) return Colors.blueAccent;
                                    return Colors.white10;
                                  }),
                                  foregroundColor: WidgetStateProperty.resolveWith<Color?>((states) {
                                    if (states.contains(WidgetState.selected)) return Colors.white;
                                    return Colors.white70;
                                  }),
                                ),
                                showSelectedIcon: false,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Text('Grace: ${state.bleGracePeriod}s', style: const TextStyle(color: Colors.white70, fontSize: 13)),
                          _helpBtn(context, 'Grace Period', 'Seconds to keep device in memory after a miss.'),
                          const SizedBox(width: 8),
                          Expanded(
                            child: SizedBox(
                              height: 32,
                              child: Slider(
                                value: state.bleGracePeriod.toDouble(), 
                                min: 0, max: 10, divisions: 10, 
                                activeColor: Colors.blueAccent, 
                                onChanged: (v) => state.setBleGracePeriod(v.round())
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                    ],
                  ),
                );
              },
            ),
          ),
        );
      },
    );
    return result ?? false;
  }

  Widget _modeChip(BuildContext context, String label, bool selected, Function(bool) onSelected) {
    return FilterChip(
      label: Center(child: Text(label)),
      selected: selected,
      onSelected: onSelected,
      selectedColor: Colors.blueAccent,
      checkmarkColor: Colors.white,
      labelStyle: TextStyle(color: selected ? Colors.white : Colors.grey.shade800, fontWeight: FontWeight.normal, fontSize: 11),
      backgroundColor: Colors.white24,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }

  Widget _rowToggle(BuildContext context, String label, bool value, Function(bool) onChanged, String help) {
    return Padding(
      padding: EdgeInsets.zero,
      child: Row(
        children: [
          Text(label, style: const TextStyle(color: Colors.white70, fontSize: 13)),
          _helpBtn(context, label, help),
          const Spacer(),
          Transform.scale(scale: 0.8, child: Switch(value: value, onChanged: (v) => onChanged(v), activeColor: Colors.blueAccent)),
        ],
      ),
    );
  }

  void _showThresholdSlider(BuildContext context, int currentValue, Function(int) onChanged) {
    showDialog(
      context: context,
      builder: (ctx) {
        int value = currentValue;
        return StatefulBuilder(
          builder: (ctx, setDialogState) => AlertDialog(
            backgroundColor: const Color(0xFF1A1A1A),
            title: const Text('Signal Threshold', style: TextStyle(color: Colors.white, fontSize: 16)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(value != 0 ? '$value dBm' : 'Off', style: TextStyle(color: value != 0 ? Colors.blueAccent : Colors.white38, fontSize: 24, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                SliderTheme(
                  data: SliderThemeData(
                    activeTrackColor: value != 0 ? Colors.blueAccent : Colors.white24,
                    inactiveTrackColor: Colors.white24,
                    thumbColor: Colors.blueAccent,
                    overlayColor: Colors.blueAccent.withValues(alpha: 0.1),
                  ),
                  child: Slider(
                    value: (value != 0 ? value : -65).toDouble(),
                    min: -100, max: -30, divisions: 14,
                    onChanged: (v) {
                      setDialogState(() => value = v.round());
                      onChanged(v.round());
                    },
                  ),
                ),
                const Text('Signals must be stronger than this level', style: TextStyle(color: Colors.white38, fontSize: 11)),
              ],
            ),
            actions: [
              if (value != 0)
                TextButton(
                  onPressed: () { setDialogState(() => value = 0); onChanged(0); },
                  child: const Text('Turn Off', style: TextStyle(color: Colors.white38)),
                ),
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Done')),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHistoryField({required TextEditingController controller, required String hint, required List<String> history, required Function(String) onChanged, int? thresholdValue, Function(int)? onThresholdChanged, FocusNode? focusNode, ValueChanged<String>? onSubmitted}) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: controller,
            focusNode: focusNode,
            onChanged: (v) => onChanged(v.trim()),
            // WHY Done: the sheet opens with the caret in this field when the
            // user pressed Start with nothing to scan for, and Done is the
            // gesture that says "that is the name" — it closes the sheet and
            // the scan begins.
            onSubmitted: onSubmitted,
            textInputAction: onSubmitted != null ? TextInputAction.done : TextInputAction.next,
            style: const TextStyle(color: Colors.white, fontSize: 14),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: const TextStyle(color: Colors.white38),
              filled: true,
              fillColor: Colors.white10,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              suffixIcon: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (controller.text.isNotEmpty)
                    IconButton(icon: const Icon(Icons.clear, size: 16, color: Colors.white38), onPressed: () { controller.clear(); onChanged(''); }, padding: EdgeInsets.zero, constraints: const BoxConstraints()),
                  PopupMenuButton<String>(
                    icon: const Icon(Icons.arrow_drop_down, color: Colors.blueAccent, size: 20),
                    color: const Color(0xFF2A2A2A),
                    onSelected: (value) { controller.text = value; onChanged(value); },
                    itemBuilder: (context) => [
                      ...history.where((s) => s != '*').map((s) => PopupMenuItem(value: s, child: Text(s, style: const TextStyle(color: Colors.white70)))),
                      if (history.where((s) => s != '*').isNotEmpty) const PopupMenuDivider(),
                      const PopupMenuItem(value: '*', child: Text('*  (match all)', style: TextStyle(color: Colors.white54, fontSize: 13))),
                    ],
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),
              suffixIconConstraints: const BoxConstraints(maxHeight: 36),
            ),
          ),
        ),
        if (thresholdValue != null && onThresholdChanged != null) ...[
          const SizedBox(width: 4),
          GestureDetector(
            onTap: () => _showThresholdSlider(context, thresholdValue, onThresholdChanged),
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: thresholdValue != 0 ? Colors.blueAccent.withValues(alpha: 0.2) : Colors.white10,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Center(
                child: Text(
                  thresholdValue != 0 ? '$thresholdValue' : 'dBm',
                  style: TextStyle(
                    color: thresholdValue != 0 ? Colors.blueAccent : Colors.white38,
                    fontSize: thresholdValue != 0 ? 10 : 11,
                    fontWeight: thresholdValue != 0 ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
              ),
            ),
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

  Widget _buildStatusSection({required String label, required bool passed, required bool active, bool hardwareOff = false, DateTime? lastMatchAt, DateTime? cycleStartAt, Duration? cycleDuration, required List<ScanUpdate> history}) {
    if (!active) return Container(color: Colors.grey.shade900);
    if (hardwareOff) {
      return Container(
        width: double.infinity,
        color: Colors.black,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(label == 'Wifi' ? Icons.wifi_off : Icons.bluetooth_disabled, color: Colors.white24, size: 40),
              const SizedBox(height: 12),
              Text('$label Off', style: const TextStyle(fontSize: 20, color: Colors.white38)),
            ],
          ),
        ),
      );
    }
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
          if (label == 'Bluetooth' && state.showCounters && lastMatchAt != null && cycleStartAt != null && cycleDuration != null)
            Positioned(
              top: 24, left: 16,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _showHistoryDialog(context, label, cycleDuration.inMilliseconds, history),
                child: ScanTimingPanel(lastUpdate: lastMatchAt, cycleStartAt: cycleStartAt, cycleDuration: cycleDuration)
              ),
            ),
        ],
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

  void _showHistoryDialog(BuildContext context, String label, int expectedMs, List<ScanUpdate> history) {
    final double expectedSecs = expectedMs / 1000.0;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        title: Text('$label Statistics', style: const TextStyle(color: Colors.white, fontSize: 18)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Expected Interval: ${expectedSecs.toStringAsFixed(1)}s', style: const TextStyle(color: Colors.blueAccent, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            const Text('Last 5 Updates:', style: TextStyle(color: Colors.white38, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.0)),
            const Divider(color: Colors.white10, height: 16),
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

  Widget _buildErrorDisplay(AppState state) {
    return Container(
      margin: const EdgeInsets.only(top: 24),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.red.withOpacity(0.1), borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.red.withOpacity(0.3))),
      child: Column(children: [Row(children: [const Icon(Icons.error_outline, color: Colors.redAccent, size: 20), const SizedBox(width: 8), Expanded(child: Text(state.error!, style: const TextStyle(color: Colors.redAccent, fontSize: 14)))]), if (state.error!.contains('Settings')) Padding(padding: const EdgeInsets.only(top: 12), child: TextButton.icon(onPressed: () => openAppSettings(), icon: const Icon(Icons.settings, size: 16), label: const Text('Open Settings'), style: TextButton.styleFrom(foregroundColor: Colors.redAccent)))]),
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
    final elapsedInCycleMs = DateTime.now().difference(widget.cycleStartAt).inMilliseconds;
    final cycleMs = widget.cycleDuration.inMilliseconds;
    final remainingMs = (cycleMs - (elapsedInCycleMs % (cycleMs > 0 ? cycleMs : 1))).clamp(0, 99999);
    
    final nextText = remainingMs < 1000 ? '<1s' : '~${(remainingMs/1000).round()}s';

    return Container(
      height: 44,
      decoration: BoxDecoration(color: Colors.black.withOpacity(0.4), borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.white10)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedBuilder(
            animation: _pulseAnimation,
            builder: (context, child) => Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), 
              decoration: BoxDecoration(color: Colors.white.withOpacity(0.1 + (0.3 * (1.0 - _pulseAnimation.value))), borderRadius: const BorderRadius.horizontal(left: Radius.circular(7))), 
              child: child
            ),
            child: Column(mainAxisSize: MainAxisSize.min, children: [const Text('LAST', style: TextStyle(color: Colors.white38, fontSize: 7, fontWeight: FontWeight.bold)), Text('${elapsedSinceMatch}s', style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold))]),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), 
            child: Column(mainAxisSize: MainAxisSize.min, children: [const Text('NEXT', style: TextStyle(color: Colors.white38, fontSize: 7, fontWeight: FontWeight.bold)), Text(nextText, style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold))])
          ),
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
