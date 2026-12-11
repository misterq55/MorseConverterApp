import '../native/morse_converter.dart';

enum MorseBreak { syllable, word }

/// Holds keyed input as letters and breaks, and renders it in the native
/// library's string format.
///
/// Format: symbols separated by 1 space, letters by 3, Korean syllables by 5,
/// and words by 7.
class MorseBuffer {
  final List<Object> _tokens = [];
  String _current = '';

  /// Symbols of the letter being keyed, e.g. `.-`.
  String get currentSymbols => _current;

  bool get isEmpty => _tokens.isEmpty && _current.isEmpty;

  MorseBreak? get trailingBreak {
    if (_current.isNotEmpty || _tokens.isEmpty) return null;
    final last = _tokens.last;
    return last is MorseBreak ? last : null;
  }

  void addSymbol(String symbol) {
    if (symbol != '.' && symbol != '-') {
      throw ArgumentError.value(symbol, 'symbol', 'must be "." or "-"');
    }
    _current += symbol;
  }

  /// Moves the current symbols into a committed letter.
  bool commitLetter() {
    if (_current.isEmpty) return false;
    _tokens.add(_current);
    _current = '';
    return true;
  }

  /// Commits the current letter and adds [kind]. A word break replaces a
  /// trailing syllable break; leading and repeated breaks are ignored.
  bool addBreak(MorseBreak kind) {
    var changed = commitLetter();
    if (_tokens.isEmpty) return changed;
    final last = _tokens.last;
    if (last is MorseBreak) {
      if (last == MorseBreak.syllable && kind == MorseBreak.word) {
        _tokens[_tokens.length - 1] = MorseBreak.word;
        return true;
      }
      return changed;
    }
    _tokens.add(kind);
    return true;
  }

  /// Removes the last symbol, or the last letter or break if none is pending.
  bool backspace() {
    if (_current.isNotEmpty) {
      _current = _current.substring(0, _current.length - 1);
      return true;
    }
    if (_tokens.isEmpty) return false;
    _tokens.removeLast();
    return true;
  }

  void clear() {
    _tokens.clear();
    _current = '';
  }

  /// Committed letters grouped as words → groups → letter codes.
  ///
  /// In Korean a group is a syllable. In English every letter is its own
  /// group and syllable breaks are ignored.
  List<List<List<String>>> words(
    MorseLanguage language, {
    bool includeCurrent = false,
  }) {
    final result = <List<List<String>>>[];
    var word = <List<String>>[];
    var group = <String>[];

    void endGroup() {
      if (group.isNotEmpty) word.add(group);
      group = <String>[];
    }

    void endWord() {
      endGroup();
      if (word.isNotEmpty) result.add(word);
      word = <List<String>>[];
    }

    final tokens = [
      ..._tokens,
      if (includeCurrent && _current.isNotEmpty) _current,
    ];
    for (final token in tokens) {
      if (token is String) {
        group.add(token);
        if (language == MorseLanguage.english) endGroup();
      } else if (token == MorseBreak.word) {
        endWord();
      } else {
        endGroup();
      }
    }
    endWord();
    return result;
  }

  /// Renders the buffer in the native library's format, without trailing gaps.
  String toMorseString(MorseLanguage language, {bool includeCurrent = true}) {
    final syllableGap = language == MorseLanguage.korean ? '     ' : '   ';
    return words(language, includeCurrent: includeCurrent)
        .map(
          (word) => word
              .map((group) => group.map(formatLetter).join('   '))
              .join(syllableGap),
        )
        .join('       ');
  }

  /// `.-` → `. -`
  static String formatLetter(String code) => code.split('').join(' ');
}
