/// Standard Morse lengths in units (ITU-R M.1677), plus the Korean syllable
/// gap used by the native library.
///
/// Input timing boundaries and the native string format are both derived from
/// these, so changing a length here keeps them in sync.
abstract final class MorseUnits {
  static const int dot = 1;
  static const int dash = 3;
  static const int symbolGap = 1;
  static const int letterGap = 3;
  static const int syllableGap = 5;
  static const int wordGap = 7;

  /// Gap of [units] in the native string format, one space per unit.
  static String spaces(int units) => ' ' * units;
}
