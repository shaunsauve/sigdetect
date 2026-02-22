import os
import re

path = 'lib/ui/scan_screen.dart'
with open(path, 'r', encoding='utf-8') as f:
    text = f.read()

# Wrap the config column in a SingleChildScrollView to prevent overflow
# and ensure the Grace Period slider at the bottom is always reachable.

old_col_start = r'return Column('
new_col_start = r'return SingleChildScrollView(child: Column('

text = text.replace(
    'child: Consumer<AppState>(\n              builder: (context, state, _) {\n                _queryController.text = state.query;\n                _wifiQueryController.text = state.wifiQuery;\n                _bleQueryController.text = state.bleQuery;\n\n                final buttonStyle = ButtonStyle(',
    'child: Consumer<AppState>(\n              builder: (context, state, _) {\n                // Only update controllers if not currently focused to avoid jumpy cursor\n                if (!_queryController.selection.isValid) _queryController.text = state.query;\n                if (!_wifiQueryController.selection.isValid) _wifiQueryController.text = state.wifiQuery;\n                if (!_bleQueryController.selection.isValid) _bleQueryController.text = state.bleQuery;\n\n                final buttonStyle = ButtonStyle('
)

# Find the Column and wrap it
text = text.replace(
    'return Column(\n                  mainAxisSize: MainAxisSize.min,',
    'return Column(\n                  mainAxisSize: MainAxisSize.min,'
)

# Let's use a more robust replacement for the whole body of the bottom sheet
# to ensure the scroll view is added and the controllers don't jump.

body_pattern = r'return Column\(.*?const SizedBox\(height: 32\),\n                  \],'
new_body = r'''return SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(child: Container(width: 40, height: 4, margin: const EdgeInsets.only(bottom: 20), decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)))),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(children: [const Text('Configuration', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)), const SizedBox(width: 8), _helpBtn(context, 'Config', 'Global settings applied to both Basic and Proximity modes.')]),
                          TextButton(onPressed: () => state.resetToDefaults(), child: const Text('Clear', style: TextStyle(color: Colors.redAccent))),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (!state.useSeparateQueries)
                        _buildHistoryField(
                          controller: _queryController,
                          hint: 'Substring to match...',
                          history: state.combinedHistory,
                          onChanged: (v) => state.setQuery(v),
                        )
                      else ...[
                        _buildHistoryField(
                          controller: _wifiQueryController,
                          hint: 'WiFi Substring...',
                          history: state.wifiHistory,
                          onChanged: (v) => state.setWifiQuery(v),
                        ),
                        const SizedBox(height: 8),
                        _buildHistoryField(
                          controller: _bleQueryController,
                          hint: 'BLE Substring...',
                          history: state.bleHistory,
                          onChanged: (v) => state.setBleQuery(v),
                        ),
                      ],
                      const SizedBox(height: 12),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Row(children: [const Text('Separate Queries', style: TextStyle(color: Colors.white70, fontSize: 14)), const SizedBox(width: 8), _helpBtn(context, 'Separate Queries', 'Use different search strings for WiFi and Bluetooth scanning.')]),
                        value: state.useSeparateQueries,
                        onChanged: (value) => state.setUseSeparateQueries(value),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Row(children: [const Text('Show Filter in Basic', style: TextStyle(color: Colors.white70, fontSize: 14)), const SizedBox(width: 8), _helpBtn(context, 'Filter Info', 'Show the search string and match counts inside the Basic mode panels.')]),
                        value: state.showFilterInBasic,
                        onChanged: (value) => state.setShowFilterInBasic(value),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Row(children: [const Text('Keep Screen On', style: TextStyle(color: Colors.white70, fontSize: 14)), const SizedBox(width: 8), _helpBtn(context, 'Keep Screen On', 'Try to prevent the device screen from turning off while a scan is active.')]),
                        value: state.keepScreenOn,
                        onChanged: (value) => state.setKeepScreenOn(value),
                      ),
                      const SizedBox(height: 12),
                      Row(children: [const Text('Enabled Modes', style: TextStyle(color: Colors.white70, fontSize: 14)), const SizedBox(width: 8), _helpBtn(context, 'Enabled Modes', 'Toggle which display modes are available during the carousel swipe cycle.')]),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: FilterChip(
                              label: const Center(child: Text('Basic')),
                              selected: state.basicEnabled,
                              onSelected: (v) => state.setBasicEnabled(v),
                              selectedColor: Colors.blueAccent,
                              checkmarkColor: Colors.white,
                              labelStyle: TextStyle(color: state.basicEnabled ? Colors.white : Colors.white54, fontWeight: state.basicEnabled ? FontWeight.bold : FontWeight.normal),
                              backgroundColor: Colors.white10,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: FilterChip(
                              label: const Center(child: Text('Proximity')),
                              selected: state.proximityEnabled,
                              onSelected: (v) => state.setProximityEnabled(v),
                              selectedColor: Colors.blueAccent,
                              checkmarkColor: Colors.white,
                              labelStyle: TextStyle(color: state.proximityEnabled ? Colors.white : Colors.white54, fontWeight: state.proximityEnabled ? FontWeight.bold : FontWeight.normal),
                              backgroundColor: Colors.white10,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Row(children: [const Text('Scan For', style: TextStyle(color: Colors.white70, fontSize: 14)), const SizedBox(width: 8), _helpBtn(context, 'Scan Technology', 'Choose whether to scan for WiFi, Bluetooth, or both simultaneously.')]),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: SegmentedButton<ScanType>(
                              segments: const [ButtonSegment(value: ScanType.both, label: Text('Both')), ButtonSegment(value: ScanType.ble, label: Text('BLE')), ButtonSegment(value: ScanType.wifi, label: Text('WiFi'))],
                              selected: {state.scanType},
                              onSelectionChanged: (newSelection) => state.setScanType(newSelection.first),
                              style: buttonStyle,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Column(
                            children: [
                              _helpBtn(context, 'WiFi Optimization', \'''Android limits WiFi scans to once every 30 seconds by default. To enable real-time detection:

1. Enable Developer Options: Go to Settings -> About Phone -> Tap "Build Number" 7 times.
2. Search Settings for "WiFi scan throttling".
3. Turn this setting OFF.

Common locations:
• Samsung: Settings -> Developer Options -> Networking
• Pixel/Stock: Settings -> System -> Developer Options -> Networking\'''),
                              const SizedBox(height: 4),
                              _helpBtn(context, 'BLE Detection', \'''Bluetooth devices do not send signals constantly. They "advertise" at fixed intervals (usually 100ms to 2s).

Why devices disappear:
• Cycle Miss: The hardware scan finished exactly between advertisement packets.
• OS Sleep: Android sometimes puts the Bluetooth chip in a low-power state.
• Grace Period: Adjust the "Grace Period" slider below to keep devices in the list longer after a miss.\'''),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(children: [const Text('Show LAST/NEXT scan counters', style: TextStyle(color: Colors.white70, fontSize: 14)), const SizedBox(width: 8), _helpBtn(context, 'Counters', 'Show hardware timings.')]),
                          Switch(value: state.showCounters, onChanged: (v) => state.setShowCounters(v), activeColor: Colors.blueAccent),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(children: [Text('BLE Grace Period: ${state.bleGracePeriod}s', style: const TextStyle(color: Colors.white70, fontSize: 14)), const SizedBox(width: 8), _helpBtn(context, 'Grace Period', 'Seconds a device stays in memory after a scan fails to include it.')]),
                      Slider(value: state.bleGracePeriod.toDouble(), min: 0, max: 10, divisions: 10, label: '${state.bleGracePeriod}s', activeColor: Colors.blueAccent, onChanged: (v) => state.setBleGracePeriod(v.round())),
                      const SizedBox(height: 32),
                    ],
                  ),
                );'''

text = re.sub(body_pattern, new_body, text, flags=re.DOTALL)

with open(path, 'w', encoding='utf-8', newline='\n') as f:
    f.write(text)

print("Config sheet wrapped in ScrollView and jumpy cursor fix applied")
