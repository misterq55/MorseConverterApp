import 'morse_units.dart';

/// Timing values for judging key input and generating output.
///
/// [wpm] sets the unit length (1 unit = 1200 / WPM ms, ITU-R M.1677).
/// Boundaries are derived from [MorseUnits]: a press is a dot below the
/// midpoint of dot and dash, and automatic commits happen after the standard
/// letter, syllable, and word gaps scaled by [inputGapPercent]. The percentage
/// never affects presses or playback.
class MorseTiming {
  const MorseTiming({
    this.wpm = defaultWpm,
    this.inputGapPercent = defaultInputGapPercent,
    this.debounce = const Duration(milliseconds: 30),
  });

  static const int minWpm = 5;
  static const int maxWpm = 30;
  static const int defaultWpm = 10;
  static const int minInputGapPercent = 75;
  static const int maxInputGapPercent = 200;
  static const int defaultInputGapPercent = 100;

  final int wpm;

  /// Scales the automatic commit boundaries relative to the standard gaps.
  final int inputGapPercent;

  /// Touches shorter than this are ignored as accidental. Touchscreen-specific,
  /// so not derived from Morse lengths.
  final Duration debounce;

  /// Presses shorter than this many units are dots, the rest are dashes.
  double get dotDashBoundaryUnits => (MorseUnits.dot + MorseUnits.dash) / 2;

  Duration get unit => Duration(microseconds: 1200000 ~/ wpm);

  Duration units(num count) =>
      Duration(microseconds: (unit.inMicroseconds * count).round());

  double toUnits(Duration duration) =>
      duration.inMicroseconds / unit.inMicroseconds;

  /// Release gap that commits the current letter (Korean: jamo).
  Duration get letterGapBoundary => _inputGap(MorseUnits.letterGap);

  /// Korean only: release gap that ends a syllable.
  Duration get syllableGapBoundary => _inputGap(MorseUnits.syllableGap);

  /// Release gap that inserts a word space.
  Duration get wordGapBoundary => _inputGap(MorseUnits.wordGap);

  Duration _inputGap(int standardUnits) =>
      units(standardUnits * inputGapPercent / 100);

  MorseTiming copyWith({int? wpm, int? inputGapPercent}) => MorseTiming(
    wpm: (wpm ?? this.wpm).clamp(minWpm, maxWpm),
    inputGapPercent: (inputGapPercent ?? this.inputGapPercent).clamp(
      minInputGapPercent,
      maxInputGapPercent,
    ),
    debounce: debounce,
  );
}
