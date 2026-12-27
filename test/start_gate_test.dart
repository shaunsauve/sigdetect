import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sigdetect/main.dart';
import 'package:sigdetect/models/announcement.dart';
import 'package:sigdetect/services/announcement_service.dart';
import 'package:sigdetect/services/permission_handler.dart';
import 'package:sigdetect/state/announcement_controller.dart';
import 'package:sigdetect/state/app_state.dart';
import 'package:sigdetect/ui/scan_screen.dart';

/// A service that never opens a socket: the app fetches announcements on
/// cold start, and a test may not depend on the network.
class _OfflineAnnouncementService extends AnnouncementService {
  _OfflineAnnouncementService() : super(baseUri: Uri.parse('https://example.invalid'));

  @override
  Future<Announcement?> fetch({String? newerThan, String? installToken}) async => null;
}

/// The Start gate.
///
/// WHY these are tests: the defect they guard against is not a crash. The
/// button looked live, the app silently refused, and the only symptom was a
/// first-run user tapping Start and nothing happening. A crash would have been
/// easier to find.
void main() {
  setUp(() {
    AppState.adapterStateStreamOverride =
        Stream<BluetoothAdapterState>.value(BluetoothAdapterState.on);
    // WHY: the permission plugin has no platform channel on a test host, so
    // without this no test could ever see a scan BEGIN — and "the scan did not
    // begin" is the very defect this guards against.
    ScanPermissionHandler.grantAll = true;
  });

  tearDown(() {
    AppState.adapterStateStreamOverride = null;
    ScanPermissionHandler.grantAll = false;
  });

  /// Wi-Fi only: the BLE plugin is unsupported on a test host, and its scan
  /// loop is a fifteen-second timer that would keep the test from settling.
  Future<void> launch(WidgetTester tester, {String? query}) async {
    SharedPreferences.setMockInitialValues({
      'ann_consent_asked': true,
      'scan_type': 'wifi',
      if (query != null) 'query': query,
    });
    final announcements = AnnouncementController(service: _OfflineAnnouncementService());
    await tester.pumpWidget(SigdetectApp(announcements: announcements));
    await tester.pumpAndSettle();
  }

  AppState stateOf(WidgetTester tester) => Provider.of<AppState>(
        tester.element(find.byType(ScanScreen)),
        listen: false,
      );

  testWidgets('with no name, Start says what it needs and opens the name field',
      (WidgetTester tester) async {
    await launch(tester);

    // The button cannot start a scan yet, and it says so.
    expect(find.text('Enter a device name to begin'), findsOneWidget);
    expect(find.text('Swipe or press Start to begin'), findsNothing);

    // And it is not inert: pressing it takes the user to the field they are
    // missing, rather than doing nothing at all.
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();

    expect(find.text('Configuration'), findsOneWidget);
    expect(find.byType(TextField), findsWidgets);
    // Nothing is scanning: the app asked for the name instead.
    expect(stateOf(tester).scanning, isFalse);
  });

  testWidgets('with a name, Start begins the scan', (WidgetTester tester) async {
    await launch(tester, query: 'office');

    // The promise the button makes is now true, so it says the old thing.
    expect(find.text('Swipe or press Start to begin'), findsOneWidget);

    await tester.tap(find.text('Start'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(stateOf(tester).scanning, isTrue);
  });

  testWidgets('a name typed on the start path begins the scan',
      (WidgetTester tester) async {
    await launch(tester);

    // The whole first run: press Start with nothing entered, type a name in
    // the field the app opened, and Done closes the sheet and starts the scan.
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'office');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(stateOf(tester).scanning, isTrue);
  });
}
