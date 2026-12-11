import 'package:flutter_test/flutter_test.dart';
import 'package:morse_converter/morse/morse_signal.dart';

void main() {
  test('gaps follow the spaces of the native format', () {
    // A, letter gap, N; then a word gap and E.
    expect(morseSignalUnits('. -   - .       .'), [1, 1, 3, 3, 3, 1, 1, 7, 1]);
    // Korean syllable gap.
    expect(morseSignalUnits('-     .'), [3, 5, 1]);
    expect(morseSignalUnits('  '), isEmpty);
  });

  test('light outputs never go below the minimum light unit', () {
    expect(outputUnit(10, light: false), const Duration(milliseconds: 120));
    expect(outputUnit(10, light: true), minLightUnit);
    expect(outputUnit(5, light: true), const Duration(milliseconds: 240));
    expect(morseSignalPattern('. -', const Duration(milliseconds: 100)), const [
      Duration(milliseconds: 100),
      Duration(milliseconds: 100),
      Duration(milliseconds: 300),
    ]);
  });
}
