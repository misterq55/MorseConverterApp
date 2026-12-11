import 'package:flutter_test/flutter_test.dart';

import 'package:morse_converter/main.dart';
import 'package:morse_converter/ui/app_settings.dart';

void main() {
  testWidgets('App shows converter title', (WidgetTester tester) async {
    await tester.pumpWidget(MyApp(settings: AppSettings()));

    expect(find.text('Morse Converter'), findsOneWidget);
  });
}
