import 'package:flutter/foundation.dart';

import '../morse/morse_timing.dart';
import '../native/morse_converter.dart';

enum KeyInputMethod { singleKey, twoButtons }

/// Settings shared by input and playback modes. Kept in memory for now.
class AppSettings extends ChangeNotifier {
  MorseTiming _timing = const MorseTiming();
  KeyInputMethod _inputMethod = KeyInputMethod.singleKey;
  bool _autoCommit = true;
  MorseLanguage _language = MorseLanguage.english;

  MorseTiming get timing => _timing;
  KeyInputMethod get inputMethod => _inputMethod;
  bool get autoCommit => _autoCommit;
  MorseLanguage get language => _language;

  set wpm(int value) {
    if (value == _timing.wpm) return;
    _timing = _timing.copyWith(wpm: value);
    notifyListeners();
  }

  set inputMethod(KeyInputMethod value) {
    if (value == _inputMethod) return;
    _inputMethod = value;
    notifyListeners();
  }

  set autoCommit(bool value) {
    if (value == _autoCommit) return;
    _autoCommit = value;
    notifyListeners();
  }

  set language(MorseLanguage value) {
    if (value == _language) return;
    _language = value;
    notifyListeners();
  }
}
