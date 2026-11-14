import 'package:flutter_test/flutter_test.dart';
import 'package:paycheck/main.dart';
import 'package:paycheck/services/database_helper.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    DatabaseHelper.setTestDatabasePath(inMemoryDatabasePath);
  });

  testWidgets('Pay Check 2.0 app load smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const PayCheckApp());
    await tester.pumpAndSettle();
    expect(find.text('Pay Check 2.0'), findsOneWidget);
  });
}
