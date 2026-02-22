import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'state/app_state.dart';
import 'ui/scan_screen.dart';

const String appVersion = '1.0.0';
const int appBuild = 108;

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SigdetectApp());
}

class SigdetectApp extends StatelessWidget {
  const SigdetectApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => AppState(),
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
