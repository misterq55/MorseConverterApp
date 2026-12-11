import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:morse_converter/morse/morse_signal.dart';
import 'package:morse_converter/native/morse_converter.dart';
import 'package:morse_converter/output/morse_output.dart';
import 'package:morse_converter/ui/app_settings.dart';
import 'package:morse_converter/ui/playback_mode.dart';

const _sos = '. . .   - - -   . . .';

void main() {
  late AppSettings settings;
  late _FakeOutput output;

  setUp(() {
    settings = AppSettings();
    output = _FakeOutput();
  });
  tearDown(() => settings.dispose());

  Future<void> pumpPlayback(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlaybackMode(
            converter: _FakeConverter(),
            settings: settings,
            output: output,
          ),
        ),
      ),
    );
    await tester.pump();
  }

  Finder playButton() => find.textContaining('재생 (');

  testWidgets('clear removes the text and the converted result', (
    tester,
  ) async {
    await pumpPlayback(tester);

    OutlinedButton clearButton() => tester.widget<OutlinedButton>(
      find.widgetWithText(OutlinedButton, '지우기'),
    );
    expect(clearButton().onPressed, isNull);

    await tester.enterText(find.byType(TextField), 'SOS');
    await tester.tap(find.text('변환'));
    await tester.pump();
    expect(find.text(_sos), findsOneWidget);

    await tester.tap(find.text('지우기'));
    await tester.pump();
    expect(find.text('SOS'), findsNothing);
    expect(find.text(_sos), findsNothing);
    expect(clearButton().onPressed, isNull);
  });

  testWidgets('only letters of the selected language can be typed', (
    tester,
  ) async {
    await pumpPlayback(tester);

    await tester.enterText(find.byType(TextField), 'Ab1 가!\nc');
    expect(find.text('Ab \nc'), findsOneWidget);

    settings.language = MorseLanguage.korean;
    await tester.pump();
    await tester.enterText(find.byType(TextField), '가A ㄱ7');
    expect(find.text('가 ㄱ'), findsOneWidget);
  });

  testWidgets('plays at the output speed and stops immediately', (
    tester,
  ) async {
    settings
      ..wpm = 20
      ..outputWpm = 10;
    await pumpPlayback(tester);
    await tester.enterText(find.byType(TextField), 'SOS');
    await tester.pump();
    await tester.tap(playButton());
    await tester.pump();

    expect(output.calls, ['play']);
    expect(output.outputs, {MorseOutputKind.sound});
    expect(output.pattern.first, const Duration(milliseconds: 120));
    expect(output.pattern, hasLength(17));

    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('정지'));
    await tester.pump();
    expect(output.calls, ['play', 'stop']);
    expect(playButton(), findsOneWidget);
  });

  testWidgets('finishes on its own at the end of the pattern', (tester) async {
    await pumpPlayback(tester);
    await tester.enterText(find.byType(TextField), 'SOS');
    await tester.pump();
    await tester.tap(playButton());
    await tester.pump();

    // SOS is 27 units of signal at 120ms.
    await tester.pump(const Duration(milliseconds: 27 * 120 + 50));
    expect(output.calls, ['play', 'finish']);
    expect(playButton(), findsOneWidget);
  });

  testWidgets('light outputs cap every output at the light unit', (
    tester,
  ) async {
    await pumpPlayback(tester);
    await tester.tap(find.text('화면'));
    await tester.pump();
    expect(find.textContaining('빛 출력은'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'SOS');
    await tester.pump();
    await tester.tap(playButton());
    await tester.pump();
    expect(output.outputs, {MorseOutputKind.sound, MorseOutputKind.screen});
    expect(output.pattern.first, minLightUnit);
    expect(find.text('화면을 탭하면 정지합니다'), findsOneWidget);

    await tester.tap(find.text('화면을 탭하면 정지합니다'));
    await tester.pump();
    expect(output.calls, ['play', 'stop']);
    expect(find.text('화면을 탭하면 정지합니다'), findsNothing);
  });

  testWidgets('changing the language stops playback and clears the text', (
    tester,
  ) async {
    await pumpPlayback(tester);
    await tester.enterText(find.byType(TextField), 'SOS');
    await tester.pump();
    await tester.tap(playButton());
    await tester.pump();

    settings.language = MorseLanguage.korean;
    await tester.pump();
    expect(output.calls, ['play', 'stop']);
    expect(find.text('SOS'), findsNothing);
    expect(find.text(_sos), findsNothing);
  });
}

class _FakeConverter extends Fake implements MorseConverter {
  @override
  String encode(String text, MorseLanguage language) => _sos;
}

class _FakeOutput implements MorseOutputDevice {
  final calls = <String>[];
  List<Duration> pattern = const [];
  Set<MorseOutputKind> outputs = const {};

  @override
  Future<Set<MorseOutputKind>> available() async =>
      MorseOutputKind.values.toSet();

  @override
  Future<void> play(
    List<Duration> pattern,
    Set<MorseOutputKind> outputs,
  ) async {
    calls.add('play');
    this.pattern = pattern;
    this.outputs = outputs;
  }

  @override
  Future<void> finish() async => calls.add('finish');

  @override
  Future<void> stop() async => calls.add('stop');
}
