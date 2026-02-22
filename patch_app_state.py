import os
import re

path = 'lib/state/app_state.dart'
with open(path, 'r', encoding='utf-8') as f:
    text = f.read()

# The file has duplicate methods at the end. 
# Let's find the correct end of the class after our intended softRestart and remove everything after it.

intended_end = r'''    _error = null;
    notifyListeners();
  }'''

# Find the LAST occurrence of our intended softRestart end
# because the duplicate follows it
idx = text.find(intended_end)
if idx != -1:
    # Look for the next method that marks the duplicate block
    dup_start = text.find('  void _updateSmoothing', idx)
    if (dup_start != -1):
        # We found the duplicate block starting with _updateSmoothing
        # Remove everything from there until the end, and then add one closing brace for the class
        text = text[:dup_start].strip() + '\n\n  Future<void> stopScan() async {\n    _bleLoopTimer?.cancel(); _bleLoopTimer = null;\n    await _bleScanner.stopScan(); await _wifiScanner.stopScan();\n    await _bleSub?.cancel(); await _wifiSub?.cancel();\n    _bleSub = null; _wifiSub = null; _scanning = false;\n    _matchedDevices = []; _matchEngine.reset(); _audioEngine.stopPulse();\n    _smoothedRssi.clear(); _selectedAudioDeviceId = null;\n    notifyListeners();\n  }\n\n  @override\n  void dispose() {\n    _bleDebugSub?.cancel(); _bleLoopTimer?.cancel();\n    _bleScanner.dispose(); _wifiScanner.dispose(); _audioEngine.dispose();\n    super.dispose();\n  }\n}'

with open(path, 'w', encoding='utf-8', newline='\n') as f:
    f.write(text)

print("Duplicates removed and file repaired")
