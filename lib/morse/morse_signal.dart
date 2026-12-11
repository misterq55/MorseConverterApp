import 'morse_units.dart';

/// Shortest light unit that stays readable on most screens and torches.
/// Provisional: 150ms caps light output at 8 WPM until tested on devices.
const minLightUnit = Duration(milliseconds: 150);

/// Unit length for playback at [wpm]. Light outputs slow every output down so
/// they stay in sync.
Duration outputUnit(int wpm, {required bool light}) {
  final unit = Duration(microseconds: 1200000 ~/ wpm);
  return light && unit < minLightUnit ? minLightUnit : unit;
}

/// Converts a Morse string in the native format into signal lengths in units.
///
/// The result alternates on, off, on, ... and starts and ends with on. Gaps
/// use the number of spaces in the string, which already matches
/// [MorseUnits] (1, 3, 5, 7).
List<int> morseSignalUnits(String morse) {
  final result = <int>[];
  var gap = 0;
  for (final char in morse.split('')) {
    final on = switch (char) {
      '.' => MorseUnits.dot,
      '-' => MorseUnits.dash,
      _ => null,
    };
    if (on == null) {
      if (char == ' ') gap++;
      continue;
    }
    if (result.isNotEmpty) result.add(gap == 0 ? MorseUnits.symbolGap : gap);
    result.add(on);
    gap = 0;
  }
  return result;
}

List<Duration> morseSignalPattern(String morse, Duration unit) => [
  for (final units in morseSignalUnits(morse)) unit * units,
];
