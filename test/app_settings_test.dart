import 'package:flutter_test/flutter_test.dart';
import 'package:morse_converter/morse/morse_timing.dart';
import 'package:morse_converter/native/morse_converter.dart';
import 'package:morse_converter/output/morse_output.dart';
import 'package:morse_converter/ui/app_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('restores all settings in a new instance', () async {
    final preferences = _MemoryPreferences();
    final settings = await AppSettings.load(preferences: preferences);
    expect(settings.language, MorseLanguage.english);
    expect(settings.inputSound, isTrue);
    expect(settings.inputVibration, isTrue);
    settings
      ..wpm = 11
      ..wpm = 16
      ..inputGapPercent = 150
      ..inputMethod = KeyInputMethod.twoButtons
      ..inputSound = false
      ..inputVibration = false
      ..autoCommit = false
      ..language = MorseLanguage.korean
      ..outputWpm = 20
      ..outputs = {MorseOutputKind.torch, MorseOutputKind.vibration};
    settings.dispose();
    await pumpEventQueue();

    expect(preferences.values['morse.language'], 'ko');
    final restored = await AppSettings.load(preferences: preferences);
    addTearDown(restored.dispose);
    expect(restored.timing.wpm, 16);
    expect(restored.timing.inputGapPercent, 150);
    expect(restored.inputMethod, KeyInputMethod.twoButtons);
    expect(restored.inputSound, isFalse);
    expect(restored.inputVibration, isFalse);
    expect(restored.autoCommit, isFalse);
    expect(restored.language, MorseLanguage.korean);
    expect(restored.outputWpm, 20);
    expect(restored.timing.wpm, isNot(restored.outputWpm));
    expect(restored.outputs, {
      MorseOutputKind.vibration,
      MorseOutputKind.torch,
    });
  });

  test('an invalid setting falls back without discarding valid ones', () async {
    final preferences = _MemoryPreferences()
      ..values.addAll({
        'morse.wpm': -1,
        'morse.inputGapPercent': '150',
        'morse.inputMethod': 'unknown',
        'morse.inputSound': 'off',
        'morse.inputVibration': false,
        'morse.autoCommit': false,
        'morse.language': 'unsupported',
        'morse.outputWpm': 31,
        'morse.outputs': ['sound', 'laser'],
      });
    final settings = await AppSettings.load(preferences: preferences);
    addTearDown(settings.dispose);

    expect(settings.timing.wpm, MorseTiming.defaultWpm);
    expect(settings.timing.inputGapPercent, MorseTiming.defaultInputGapPercent);
    expect(settings.inputMethod, KeyInputMethod.singleKey);
    expect(settings.inputSound, isTrue);
    expect(settings.inputVibration, isFalse);
    expect(settings.autoCommit, isFalse);
    expect(settings.language, MorseLanguage.english);
    expect(settings.outputWpm, MorseTiming.defaultWpm);
    expect(settings.outputs, {MorseOutputKind.sound});
  });
}

class _MemoryPreferences extends Fake implements SharedPreferencesAsync {
  final values = <String, Object>{};

  @override
  Future<Map<String, Object?>> getAll({Set<String>? allowList}) async => {
    for (final entry in values.entries)
      if (allowList == null || allowList.contains(entry.key))
        entry.key: entry.value,
  };

  @override
  Future<void> setInt(String key, int value) async => values[key] = value;

  @override
  Future<void> setBool(String key, bool value) async => values[key] = value;

  @override
  Future<void> setString(String key, String value) async => values[key] = value;

  @override
  Future<void> setStringList(String key, List<String> value) async =>
      values[key] = value;
}
