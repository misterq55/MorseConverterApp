import '../native/morse_converter.dart';
import 'morse_buffer.dart';
import 'morse_timing.dart';

enum PressKind { dot, dash, ignored }

enum GapKind { sameLetter, letter, syllable, word }

/// Measured press, kept for the development overlay.
class PressInfo {
  const PressInfo(this.duration, this.units, this.kind);

  final Duration duration;
  final double units;
  final PressKind kind;
}

/// Measured release gap, kept for the development overlay.
class GapInfo {
  const GapInfo(this.duration, this.units, this.kind);

  final Duration duration;
  final double units;
  final GapKind kind;
}

/// Turns key presses and release gaps into symbols and breaks.
///
/// Times are durations on a single monotonic clock supplied by the caller,
/// which keeps the logic deterministic and testable.
class MorseKeyer {
  MorseKeyer({
    required this.buffer,
    required this.timing,
    required this.language,
    this.autoCommit = true,
  });

  final MorseBuffer buffer;
  MorseTiming timing;
  MorseLanguage language;
  bool autoCommit;

  Duration? _downAt;
  Duration? _lastInputAt;
  GapKind _gapStage = GapKind.sameLetter;

  PressInfo? lastPress;
  GapInfo? lastGap;

  bool get isDown => _downAt != null;

  void keyDown(Duration now) {
    if (_downAt != null) return;
    _catchUpGap(now, record: true);
    _downAt = now;
  }

  /// Ends a press and adds a dot or dash. Returns null if no press was active.
  PressInfo? keyUp(Duration now) {
    final downAt = _downAt;
    if (downAt == null) return null;
    _downAt = null;
    final duration = now - downAt;
    final units = timing.toUnits(duration);
    if (duration < timing.debounce) {
      return lastPress = PressInfo(duration, units, PressKind.ignored);
    }
    final isDot = units < timing.dotDashBoundaryUnits;
    buffer.addSymbol(isDot ? '.' : '-');
    _markInput(now);
    return lastPress = PressInfo(
      duration,
      units,
      isDot ? PressKind.dot : PressKind.dash,
    );
  }

  /// Drops an active press without adding a symbol.
  void cancelPress() => _downAt = null;

  /// Adds a symbol directly (two-button input). The gap is measured from the
  /// previous symbol.
  void addSymbol(String symbol, Duration now) {
    if (_downAt != null) return;
    _catchUpGap(now, record: true);
    buffer.addSymbol(symbol);
    _markInput(now);
  }

  /// Applies automatic commits for the time elapsed since the last symbol.
  /// Returns true if the buffer changed.
  bool idle(Duration now) {
    if (_downAt != null) return false;
    return _catchUpGap(now, record: false);
  }

  /// Time from [now] until the next automatic commit, or null if none is due.
  Duration? timeUntilNextCommit(Duration now) {
    final last = _lastInputAt;
    if (!autoCommit || _downAt != null || last == null) return null;
    final next = _nextBoundaryUnits();
    if (next == null) return null;
    final remaining = last + timing.units(next) - now;
    return remaining.isNegative ? Duration.zero : remaining;
  }

  void commitLetter() => _manual(buffer.commitLetter);

  void commitSyllable() => _manual(
    () => buffer.addBreak(
      language == MorseLanguage.korean ? MorseBreak.syllable : MorseBreak.word,
    ),
  );

  void commitWord() => _manual(() => buffer.addBreak(MorseBreak.word));

  void backspace() => _manual(buffer.backspace);

  void clear() {
    buffer.clear();
    _resetGap();
    lastPress = null;
    lastGap = null;
  }

  /// Stops pending automatic commits, e.g. after changing settings.
  void resetGap() => _resetGap();

  void _manual(bool Function() action) {
    action();
    _resetGap();
  }

  void _resetGap() {
    _lastInputAt = null;
    _gapStage = GapKind.sameLetter;
  }

  void _markInput(Duration now) {
    _lastInputAt = now;
    _gapStage = GapKind.sameLetter;
  }

  double? _nextBoundaryUnits() => switch (_gapStage) {
    GapKind.sameLetter => timing.letterGapBoundaryUnits,
    GapKind.letter when language == MorseLanguage.korean =>
      timing.syllableGapBoundaryUnits,
    GapKind.letter || GapKind.syllable => timing.wordGapBoundaryUnits(language),
    GapKind.word => null,
  };

  bool _catchUpGap(Duration now, {required bool record}) {
    final last = _lastInputAt;
    if (last == null) return false;
    final gap = now - last;
    final units = timing.toUnits(gap);
    var changed = false;
    if (autoCommit) {
      double? next;
      while ((next = _nextBoundaryUnits()) != null && units >= next!) {
        _gapStage = _advance(_gapStage);
        changed |= switch (_gapStage) {
          GapKind.letter => buffer.commitLetter(),
          GapKind.syllable => buffer.addBreak(MorseBreak.syllable),
          GapKind.word => buffer.addBreak(MorseBreak.word),
          GapKind.sameLetter => false,
        };
      }
    }
    if (record) lastGap = GapInfo(gap, units, _classifyGap(units));
    return changed;
  }

  GapKind _advance(GapKind stage) => switch (stage) {
    GapKind.sameLetter => GapKind.letter,
    GapKind.letter when language == MorseLanguage.korean => GapKind.syllable,
    GapKind.letter || GapKind.syllable => GapKind.word,
    GapKind.word => GapKind.word,
  };

  GapKind _classifyGap(double units) {
    if (units >= timing.wordGapBoundaryUnits(language)) return GapKind.word;
    if (language == MorseLanguage.korean &&
        units >= timing.syllableGapBoundaryUnits) {
      return GapKind.syllable;
    }
    if (units >= timing.letterGapBoundaryUnits) return GapKind.letter;
    return GapKind.sameLetter;
  }
}
