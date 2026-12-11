import 'package:flutter_test/flutter_test.dart';

import 'package:morse_converter/main.dart';

void main() {
  testWidgets('App shows converter title', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());

    expect(find.text('Morse Converter'), findsOneWidget);
  });
}
