import 'package:flutter_test/flutter_test.dart';
import 'package:paycheck/main.dart';

void main() {
  testWidgets('Pay Check 2.0 app load smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const PayCheckApp());
    expect(find.text('Pay Check 2.0'), findsOneWidget);
  });
}
