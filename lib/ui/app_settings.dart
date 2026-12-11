import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../morse/morse_timing.dart';
import '../native/morse_converter.dart';
import '../output/morse_output.dart';

enum KeyInputMethod { singleKey, twoButtons }

/// Settings shared by input and playback modes.
class AppSettings extends ChangeNotifier {
  AppSettings() : this._(null);

  AppSettings._(this._preferences);

  static const _wpmKey = 'morse.wpm';
  static const _gapKey = 'morse.inputGapPercent';
  static const _inputMethodKey = 'morse.inputMethod';
  static const _inputSoundKey = 'morse.inputSound';
  static const _inputVibrationKey = 'morse.inputVibration';
  static const _autoCommitKey = 'morse.autoCommit';
  static const _languageKey = 'morse.language';
  static const _outputWpmKey = 'morse.outputWpm';
  static const _outputsKey = 'morse.outputs';
  static const _keys = {
    _wpmKey,
    _outputWpmKey,
    _outputsKey,
    _gapKey,
    _inputMethodKey,
    _inputSoundKey,
    _inputVibrationKey,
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
  static final _outputsById = {
    for (final kind in MorseOutputKind.values) kind.name: kind,
  };

  final SharedPreferencesAsync? _preferences;
  Future<void> _pendingWrite = Future<void>.value();

  MorseTiming _timing = const MorseTiming();
  KeyInputMethod _inputMethod = KeyInputMethod.singleKey;
  bool _inputSound = true;
  bool _inputVibration = true;
  bool _autoCommit = true;
  MorseLanguage _language = MorseLanguage.english;
  int _outputWpm = MorseTiming.defaultWpm;
  Set<MorseOutputKind> _outputs = {MorseOutputKind.sound};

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

    final wpm = _read<int>(values, _wpmKey, _isValidWpm);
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
    settings._inputSound =
        _read<bool>(values, _inputSoundKey) ?? settings._inputSound;
    settings._inputVibration =
        _read<bool>(values, _inputVibrationKey) ?? settings._inputVibration;
    settings._autoCommit =
        _read<bool>(values, _autoCommitKey) ?? settings._autoCommit;
    settings._language = _languagesById[languageId] ?? settings._language;
    settings._outputWpm =
        _read<int>(values, _outputWpmKey, _isValidWpm) ?? settings._outputWpm;
    final outputIds = _read<List<Object?>>(
      values,
      _outputsKey,
      (ids) => ids.every(_outputsById.containsKey),
    );
    if (outputIds != null) {
      settings._outputs = {for (final id in outputIds) _outputsById[id]!};
    }
    return settings;
  }

  static bool _isValidWpm(int value) =>
      value >= MorseTiming.minWpm && value <= MorseTiming.maxWpm;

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
  bool get inputSound => _inputSound;
  bool get inputVibration => _inputVibration;
  bool get autoCommit => _autoCommit;
  MorseLanguage get language => _language;

  /// Playback speed, separate from the input [timing].
  int get outputWpm => _outputWpm;
  Set<MorseOutputKind> get outputs => Set.unmodifiable(_outputs);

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

  set inputSound(bool value) {
    if (value == _inputSound) return;
    _inputSound = value;
    _save((store) => store.setBool(_inputSoundKey, value));
    notifyListeners();
  }

  set inputVibration(bool value) {
    if (value == _inputVibration) return;
    _inputVibration = value;
    _save((store) => store.setBool(_inputVibrationKey, value));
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

  set outputWpm(int value) {
    final wpm = value.clamp(MorseTiming.minWpm, MorseTiming.maxWpm);
    if (wpm == _outputWpm) return;
    _outputWpm = wpm;
    _save((store) => store.setInt(_outputWpmKey, wpm));
    notifyListeners();
  }

  set outputs(Set<MorseOutputKind> value) {
    if (setEquals(value, _outputs)) return;
    _outputs = {...value};
    final ids = [
      for (final kind in MorseOutputKind.values)
        if (value.contains(kind)) kind.name,
    ];
    _save((store) => store.setStringList(_outputsKey, ids));
    notifyListeners();
  }
}
