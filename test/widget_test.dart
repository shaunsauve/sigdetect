import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sigdetect/main.dart';
import 'package:sigdetect/models/announcement.dart';
import 'package:sigdetect/services/announcement_service.dart';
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

void main() {
  setUp(() {
    // WHY: there is no BLE plugin on the test host, so AppState is handed a
    // fake adapter-state stream instead of the platform's.
    AppState.adapterStateStreamOverride =
        Stream<BluetoothAdapterState>.value(BluetoothAdapterState.on);
    // WHY: no persisted state, so the screen always starts from the defaults.
    // The consent prompt is marked as already answered so the test starts on
    // the app's own screen rather than on a modal.
    SharedPreferences.setMockInitialValues({'ann_consent_asked': true});
  });

  tearDown(() {
    AppState.adapterStateStreamOverride = null;
  });

  testWidgets('App renders scan screen', (WidgetTester tester) async {
    final announcements = AnnouncementController(service: _OfflineAnnouncementService());
    await tester.pumpWidget(SigdetectApp(announcements: announcements));
    await tester.pumpAndSettle();

    // The app's single screen is built.
    expect(find.byType(ScanScreen), findsOneWidget);

    // Its primary control: the Start button on the initial screen.
    expect(find.text('Start'), findsOneWidget);

    // The guidance shown directly under it. With no name entered the app
    // cannot match anything, so it says what it needs rather than promising
    // a start it cannot deliver.
    expect(find.text('Enter a device name to begin'), findsOneWidget);

    // Configuration is still reachable from the header.
    expect(find.byIcon(Icons.settings), findsOneWidget);
  });
}
