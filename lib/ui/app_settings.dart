import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../morse/morse_timing.dart';
import '../native/morse_converter.dart';

enum KeyInputMethod { singleKey, twoButtons }

/// Settings shared by input and playback modes.
class AppSettings extends ChangeNotifier {
  AppSettings() : this._(null);

  AppSettings._(this._preferences);

  static const _wpmKey = 'morse.wpm';
  static const _gapKey = 'morse.inputGapPercent';
  static const _inputMethodKey = 'morse.inputMethod';
  static const _autoCommitKey = 'morse.autoCommit';
  static const _languageKey = 'morse.language';
  static const _keys = {
    _wpmKey,
    _gapKey,
    _inputMethodKey,
    _autoCommitKey,
    _languageKey,
  };

  static const _languagesById = {
    'en': MorseLanguage.english,
    'ko': MorseLanguage.korean,
  };
  static final _inputMethodsById = {
    for (final method in KeyInputMethod.values) method.name: method,
  };

  final SharedPreferencesAsync? _preferences;
  Future<void> _pendingWrite = Future<void>.value();

  MorseTiming _timing = const MorseTiming();
  KeyInputMethod _inputMethod = KeyInputMethod.singleKey;
  bool _autoCommit = true;
  MorseLanguage _language = MorseLanguage.english;

  static Future<AppSettings> load({SharedPreferencesAsync? preferences}) async {
    final store = preferences ?? SharedPreferencesAsync();
    final settings = AppSettings._(store);
    final Map<String, Object?> values;
    try {
      values = await store.getAll(allowList: _keys);
    } catch (e) {
      if (e is! PlatformException && e is! MissingPluginException) rethrow;
      debugPrint('Could not load Morse settings: $e');
      return settings;
    }

    final wpm = _read<int>(
      values,
      _wpmKey,
      (value) => value >= MorseTiming.minWpm && value <= MorseTiming.maxWpm,
    );
    final gap = _read<int>(
      values,
      _gapKey,
      (value) =>
          value >= MorseTiming.minInputGapPercent &&
          value <= MorseTiming.maxInputGapPercent,
    );
    final methodId = _read<String>(
      values,
      _inputMethodKey,
      _inputMethodsById.containsKey,
    );
    final languageId = _read<String>(
      values,
      _languageKey,
      _languagesById.containsKey,
    );
    settings._timing = settings._timing.copyWith(
      wpm: wpm,
      inputGapPercent: gap,
    );
    settings._inputMethod =
        _inputMethodsById[methodId] ?? settings._inputMethod;
    settings._autoCommit =
        _read<bool>(values, _autoCommitKey) ?? settings._autoCommit;
    settings._language = _languagesById[languageId] ?? settings._language;
    return settings;
  }

  static T? _read<T>(
    Map<String, Object?> values,
    String key, [
    bool Function(T)? isValid,
  ]) {
    if (!values.containsKey(key)) return null;
    final value = values[key];
    if (value is T && (isValid == null || isValid(value))) return value;
    debugPrint('Ignoring invalid Morse setting: $key');
    return null;
  }

  void _save(Future<void> Function(SharedPreferencesAsync) write) {
    final store = _preferences;
    if (store == null) return;
    // Keep rapid slider changes in order so the latest value wins.
    _pendingWrite = _pendingWrite.then((_) async {
      try {
        await write(store);
      } catch (e) {
        if (e is! PlatformException && e is! MissingPluginException) rethrow;
        debugPrint('Could not save Morse setting: $e');
      }
    });
  }

  MorseTiming get timing => _timing;
  KeyInputMethod get inputMethod => _inputMethod;
  bool get autoCommit => _autoCommit;
  MorseLanguage get language => _language;

  set wpm(int value) {
    final timing = _timing.copyWith(wpm: value);
    if (timing.wpm == _timing.wpm) return;
    _timing = timing;
    _save((store) => store.setInt(_wpmKey, timing.wpm));
    notifyListeners();
  }

  set inputGapPercent(int value) {
    final timing = _timing.copyWith(inputGapPercent: value);
    if (timing.inputGapPercent == _timing.inputGapPercent) return;
    _timing = timing;
    _save((store) => store.setInt(_gapKey, timing.inputGapPercent));
    notifyListeners();
  }

  set inputMethod(KeyInputMethod value) {
    if (value == _inputMethod) return;
    _inputMethod = value;
    _save((store) => store.setString(_inputMethodKey, value.name));
    notifyListeners();
  }

  set autoCommit(bool value) {
    if (value == _autoCommit) return;
    _autoCommit = value;
    _save((store) => store.setBool(_autoCommitKey, value));
    notifyListeners();
  }

  set language(MorseLanguage value) {
    if (value == _language) return;
    _language = value;
    final id = _languagesById.entries.firstWhere(
      (entry) => entry.value == value,
    );
    _save((store) => store.setString(_languageKey, id.key));
    notifyListeners();
  }
}
