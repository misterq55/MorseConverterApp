import '../native/morse_converter.dart';

/// Timing values for judging key input and generating output.
///
/// All lengths follow the ITU-R M.1677 unit system (1 unit = 1200 / WPM ms).
/// Only [wpm] is exposed to users for now; the boundaries are defaults kept
/// here so they can be turned into options later without touching callers.
class MorseTiming {
  const MorseTiming({
    this.wpm = defaultWpm,
    this.dotDashBoundaryUnits = 2,
    this.letterGapBoundaryUnits = 2,
    this.syllableGapBoundaryUnits = 4,
    this.englishWordGapBoundaryUnits = 5,
    this.koreanWordGapBoundaryUnits = 6,
    this.debounce = const Duration(milliseconds: 30),
  });

  static const int minWpm = 5;
  static const int maxWpm = 30;
  static const int defaultWpm = 12;

  final int wpm;

  /// Presses shorter than this are dots, the rest are dashes (dot 1 / dash 3).
  final double dotDashBoundaryUnits;

  /// Release gaps at least this long commit the current letter (1 / 3).
  final double letterGapBoundaryUnits;

  /// Korean only: release gaps at least this long end a syllable (3 / 5).
  final double syllableGapBoundaryUnits;

  /// English: release gaps at least this long insert a word space (3 / 7).
  final double englishWordGapBoundaryUnits;

  /// Korean: release gaps at least this long insert a word space (5 / 7).
  final double koreanWordGapBoundaryUnits;

  /// Touches shorter than this are ignored as accidental.
  final Duration debounce;

  Duration get unit => Duration(microseconds: 1200000 ~/ wpm);

  Duration units(num count) =>
      Duration(microseconds: (unit.inMicroseconds * count).round());

  double toUnits(Duration duration) =>
      duration.inMicroseconds / unit.inMicroseconds;

  double wordGapBoundaryUnits(MorseLanguage language) =>
      language == MorseLanguage.korean
      ? koreanWordGapBoundaryUnits
      : englishWordGapBoundaryUnits;

  MorseTiming copyWith({int? wpm}) => MorseTiming(
    wpm: (wpm ?? this.wpm).clamp(minWpm, maxWpm),
    dotDashBoundaryUnits: dotDashBoundaryUnits,
    letterGapBoundaryUnits: letterGapBoundaryUnits,
    syllableGapBoundaryUnits: syllableGapBoundaryUnits,
    englishWordGapBoundaryUnits: englishWordGapBoundaryUnits,
    koreanWordGapBoundaryUnits: koreanWordGapBoundaryUnits,
    debounce: debounce,
  );
}
