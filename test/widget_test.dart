import 'package:flutter_test/flutter_test.dart';
import 'package:cocokin/main.dart';

void main() {
  testWidgets('BYOU app smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const CocokinApp());
    expect(find.text('BYOU'), findsOneWidget);
  });
}
