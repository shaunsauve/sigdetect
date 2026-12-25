import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'state/announcement_controller.dart';
import 'state/app_state.dart';
import 'ui/scan_screen.dart';

const String appVersion = '1.0.0';
const int appBuild = 120;

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SigdetectApp());
}

class SigdetectApp extends StatelessWidget {
  const SigdetectApp({super.key, this.announcements});

  /// Injectable so a test can supply a controller that never touches the
  /// network. Production leaves it null and gets its own.
  final AnnouncementController? announcements;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      // WHY one provider: the app's state owns the announcement surface, so
      // there is a single place that knows what the server has said.
      create: (_) => AppState(announcements: announcements),
      child: MaterialApp(
        title: 'sigdetect',
        theme: ThemeData(
          colorSchemeSeed: Colors.blueGrey,
          useMaterial3: true,
        ),
        home: const ScanScreen(),
        debugShowCheckedModeBanner: false,
      ),
    );
  }
}
