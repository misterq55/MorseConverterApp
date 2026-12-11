import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:morse_converter/native/morse_converter.dart';
import 'package:morse_converter/ui/app_settings.dart';
import 'package:morse_converter/ui/input_mode.dart';

void main() {
  const outputChannel = MethodChannel('morse_converter/output');
  late List<MethodCall> tone;
  late List<MethodCall> haptics;
  late AppSettings settings;

  setUp(() {
    tone = [];
    haptics = [];
    settings = AppSettings()..autoCommit = false;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(outputChannel, (call) async {
      tone.add(call);
      return null;
    });
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') haptics.add(call);
      return null;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(outputChannel, null);
      messenger.setMockMethodCallHandler(SystemChannels.platform, null);
      settings.dispose();
    });
  });

  Future<void> pumpInput(WidgetTester tester, {bool active = true}) =>
      tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: InputMode(
              converter: _FakeConverter(),
              settings: settings,
              active: active,
            ),
          ),
        ),
      );

  testWidgets('a held key starts a sustained beep and one haptic', (
    tester,
  ) async {
    await pumpInput(tester);
    final key = find.text('탭');
    final held = await tester.startGesture(tester.getCenter(key));
    expect(tone.single.method, 'startInputTone');
    expect(tone.single.arguments, isEmpty);
    expect(haptics.single.arguments, 'HapticFeedbackType.lightImpact');

    await tester.pump(const Duration(milliseconds: 300));
    expect(tone, hasLength(1));
    expect(haptics, hasLength(1));
    await held.up();
    expect(tone.last.method, 'stopInputTone');
  });

  testWidgets('dot and dash sound for input WPM units, not release time', (
    tester,
  ) async {
    settings
      ..inputMethod = KeyInputMethod.twoButtons
      ..wpm = 12
      ..outputWpm = 20
      ..inputGapPercent = 150;
    await pumpInput(tester);
    await tester.tap(find.text('·'));
    await tester.tap(find.text('−'));

    expect(tone.map((call) => call.method), [
      'startInputTone',
      'startInputTone',
    ]);
    expect(tone.map((call) => call.arguments), [
      {'durationMs': 100},
      {'durationMs': 300},
    ]);
    expect(haptics, hasLength(2));
  });

  testWidgets('sound and vibration switches have independent effects', (
    tester,
  ) async {
    settings.inputSound = false;
    await pumpInput(tester);
    final key = find.text('탭');
    await tester.tap(key);
    expect(tone, isEmpty);
    expect(haptics, hasLength(1));

    settings
      ..inputSound = true
      ..inputVibration = false;
    await tester.pump();
    await tester.tap(key);
    expect(tone.map((call) => call.method), [
      'startInputTone',
      'stopInputTone',
    ]);
    expect(haptics, hasLength(1));
  });

  testWidgets('cancelling a pointer and leaving input stop held tones', (
    tester,
  ) async {
    await pumpInput(tester);
    final key = find.text('탭');
    final cancelled = await tester.startGesture(tester.getCenter(key));
    await cancelled.cancel();
    final held = await tester.startGesture(tester.getCenter(key));
    await pumpInput(tester, active: false);
    await held.up();
    expect(tone.map((call) => call.method), [
      'startInputTone',
      'stopInputTone',
      'startInputTone',
      'stopInputTone',
    ]);
  });

  testWidgets('backgrounding and disabling sound stop held tones', (
    tester,
  ) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await pumpInput(tester);
    final key = find.text('탭');
    final first = await tester.startGesture(tester.getCenter(key));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    expect(tone.last.method, 'stopInputTone');
    await first.up();

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final second = await tester.startGesture(tester.getCenter(key));
    expect(tone.last.method, 'startInputTone');
    settings.inputSound = false;
    expect(tone.last.method, 'stopInputTone');
    await second.up();
  });
}

class _FakeConverter implements MorseConverter {
  @override
  String decode(String morse, MorseLanguage language) => morse;

  @override
  String encode(String text, MorseLanguage language) => text;

  @override
  void dispose() {}
}
