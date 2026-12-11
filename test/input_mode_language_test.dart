import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:morse_converter/native/morse_converter.dart';
import 'package:morse_converter/ui/app_settings.dart';
import 'package:morse_converter/ui/input_mode.dart';

class FakeConverter implements MorseConverter {
  @override
  String decode(String morse, MorseLanguage language) => 'decoded:$morse';

  @override
  String encode(String text, MorseLanguage language) => text;

  @override
  void dispose() {}
}

void main() {
  testWidgets('language changes clear input and cancel an active press', (
    tester,
  ) async {
    final settings = AppSettings()
      ..inputMethod = KeyInputMethod.twoButtons
      ..autoCommit = false;
    addTearDown(settings.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: InputMode(converter: FakeConverter(), settings: settings),
        ),
      ),
    );

    await tester.tap(find.text('·'));
    await tester.pump();
    await tester.tap(find.text('글자 확정'));
    await tester.pump();
    expect(find.text('decoded:.|'), findsOneWidget);

    settings.wpm = 11;
    await tester.pump();
    expect(find.text('decoded:.|'), findsOneWidget);

    settings.inputMethod = KeyInputMethod.singleKey;
    await tester.pump();
    final held = await tester.startGesture(tester.getCenter(find.text('탭')));
    settings.language = MorseLanguage.korean;
    await tester.pump();
    expect(find.text('키를 눌러 입력하세요'), findsOneWidget);

    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await held.up();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('키를 눌러 입력하세요'), findsOneWidget);

    settings.inputMethod = KeyInputMethod.twoButtons;
    await tester.pump();
    await tester.tap(find.text('·'));
    await tester.pump();
    await tester.tap(find.text('자모 확정'));
    await tester.pump();
    expect(find.text('decoded:.|'), findsOneWidget);
  });
}
