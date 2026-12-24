import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sigdetect/main.dart';
import 'package:sigdetect/state/app_state.dart';
import 'package:sigdetect/ui/scan_screen.dart';

void main() {
  setUp(() {
    // WHY: there is no BLE plugin on the test host, so AppState is handed a
    // fake adapter-state stream instead of the platform's.
    AppState.adapterStateStreamOverride =
        Stream<BluetoothAdapterState>.value(BluetoothAdapterState.on);
    // WHY: no persisted state, so the screen always starts from the defaults.
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() {
    AppState.adapterStateStreamOverride = null;
  });

  testWidgets('App renders scan screen', (WidgetTester tester) async {
    await tester.pumpWidget(const SigdetectApp());
    await tester.pumpAndSettle();

    // The app's single screen is built.
    expect(find.byType(ScanScreen), findsOneWidget);

    // Its primary control: the Start button on the initial screen.
    expect(find.text('Start'), findsOneWidget);

    // The guidance shown directly under it.
    expect(find.text('Swipe or press Start to begin'), findsOneWidget);

    // Configuration is still reachable from the header.
    expect(find.byIcon(Icons.settings), findsOneWidget);
  });
}
