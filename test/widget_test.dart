import 'package:flutter_test/flutter_test.dart';
import 'package:sigdetect/main.dart';

void main() {
  testWidgets('App renders scan screen', (WidgetTester tester) async {
    await tester.pumpWidget(const SigdetectApp());
    await tester.pumpAndSettle();
    expect(find.text('Start'), findsOneWidget);
    expect(find.text('Configure substring in settings to begin'), findsOneWidget);
  });
}
