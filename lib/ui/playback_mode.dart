import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../morse/morse_signal.dart';
import '../native/morse_converter.dart';
import '../output/morse_output.dart';
import 'app_settings.dart';

const _outputLabels = {
  MorseOutputKind.sound: '소리',
  MorseOutputKind.vibration: '진동',
  MorseOutputKind.screen: '화면',
  MorseOutputKind.torch: '손전등',
};

const _lightOutputs = {MorseOutputKind.screen, MorseOutputKind.torch};

/// Only letters of the selected codebook, spaces, and line breaks.
final _allowedText = {
  MorseLanguage.english: RegExp(r'[A-Za-z \n]'),
  MorseLanguage.korean: RegExp('[\uAC00-\uD7A3\u3131-\u318E \n]'),
};

/// Playback mode: converts plain text to Morse code and plays it.
class PlaybackMode extends StatefulWidget {
  const PlaybackMode({
    super.key,
    required this.converter,
    required this.settings,
    this.output = const PlatformMorseOutput(),
    this.active = true,
  });

  final MorseConverter converter;
  final AppSettings settings;
  final MorseOutputDevice output;

  /// Playback stops when the mode is hidden.
  final bool active;

  @override
  State<PlaybackMode> createState() => _PlaybackModeState();
}

class _PlaybackModeState extends State<PlaybackMode> {
  final _input = TextEditingController();
  final _flash = OverlayPortalController();
  late final AppLifecycleListener _lifecycle;
  late MorseLanguage _language;
  Set<MorseOutputKind> _available = {MorseOutputKind.screen};
  String _result = '';
  String? _error;

  List<Duration> _pattern = const [];
  final _stopwatch = clock.stopwatch();
  Timer? _timer;
  int _step = 0;
  Duration _deadline = Duration.zero;
  bool _lit = false;

  AppSettings get _settings => widget.settings;
  bool get _playing => _stopwatch.isRunning;

  @override
  void initState() {
    super.initState();
    _language = _settings.language;
    _settings.addListener(_onSettingsChanged);
    _lifecycle = AppLifecycleListener(onHide: _stop);
    widget.output.available().then((available) {
      if (mounted) setState(() => _available = available);
    });
  }

  @override
  void didUpdateWidget(PlaybackMode oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.active) _stop();
  }

  @override
  void dispose() {
    _settings.removeListener(_onSettingsChanged);
    _lifecycle.dispose();
    if (_playing) {
      _timer?.cancel();
      widget.output.stop();
    }
    _input.dispose();
    super.dispose();
  }

  void _onSettingsChanged() {
    if (_language != _settings.language) {
      _language = _settings.language;
      _clear();
    } else {
      setState(() {});
    }
  }

  Set<MorseOutputKind> get _selectedOutputs =>
      _settings.outputs.intersection(_available);

  bool get _lightSelected => _selectedOutputs.any(_lightOutputs.contains);

  /// Returns the Morse string, or null after showing an error.
  String? _encode() {
    try {
      var text = _input.text.replaceAll('\n', ' ');
      if (_language == MorseLanguage.english) text = text.toUpperCase();
      final morse = widget.converter.encode(text, _language);
      setState(() {
        _result = morse;
        _error = null;
      });
      return morse;
    } catch (e) {
      setState(() {
        _result = '';
        _error = '$e';
      });
      return null;
    }
  }

  void _convert() => _encode();

  void _play() {
    final morse = _encode();
    if (morse == null) return;
    final outputs = _selectedOutputs;
    final unit = outputUnit(_settings.outputWpm, light: _lightSelected);
    final pattern = morseSignalPattern(morse, unit);
    if (pattern.isEmpty) {
      setState(() => _error = '재생할 부호가 없습니다.');
      return;
    }
    widget.output.play(pattern, outputs);
    setState(() {
      _pattern = pattern;
      _step = 0;
      _deadline = Duration.zero;
      _lit = true;
      _stopwatch
        ..reset()
        ..start();
    });
    if (outputs.contains(MorseOutputKind.screen)) _flash.show();
    _advance();
  }

  void _advance() {
    _deadline += _pattern[_step];
    _timer = Timer(_deadline - _stopwatch.elapsed, () {
      if (!mounted || !_playing) return;
      _step++;
      if (_step == _pattern.length) {
        _end();
        widget.output.finish();
        return;
      }
      setState(() => _lit = _step.isEven);
      _advance();
    });
  }

  void _stop() {
    if (!_playing) return;
    _end();
    widget.output.stop();
  }

  void _end() {
    _timer?.cancel();
    _timer = null;
    _stopwatch.stop();
    if (_flash.isShowing) _flash.hide();
    if (mounted) setState(() => _lit = false);
  }

  void _clear() {
    _stop();
    _input.clear();
    setState(() {
      _result = '';
      _error = null;
    });
  }

  void _toggleOutput(MorseOutputKind kind, bool selected) {
    final outputs = {..._settings.outputs};
    selected ? outputs.add(kind) : outputs.remove(kind);
    _settings.outputs = outputs;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lightCapped =
        _lightSelected &&
        outputUnit(_settings.outputWpm, light: false) < minLightUnit;
    return OverlayPortal(
      controller: _flash,
      overlayChildBuilder: (context) => Positioned.fill(
        child: GestureDetector(
          onTap: _stop,
          child: ColoredBox(
            color: _lit ? Colors.white : Colors.black,
            child: SafeArea(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    '화면을 탭하면 정지합니다',
                    style: TextStyle(
                      color: Colors.grey.shade600,
                      fontSize: 14,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _input,
            minLines: 2,
            maxLines: 6,
            inputFormatters: [
              FilteringTextInputFormatter.allow(_allowedText[_language]!),
            ],
            decoration: InputDecoration(
              border: const OutlineInputBorder(),
              labelText: '평문 입력',
              helperText: _language == MorseLanguage.english
                  ? '영문자와 공백만 입력됩니다'
                  : '한글과 공백만 입력됩니다',
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              for (final kind in MorseOutputKind.values)
                FilterChip(
                  label: Text(_outputLabels[kind]!),
                  selected:
                      _available.contains(kind) &&
                      _settings.outputs.contains(kind),
                  onSelected: _available.contains(kind) && !_playing
                      ? (selected) => _toggleOutput(kind, selected)
                      : null,
                ),
            ],
          ),
          if (lightCapped)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '빛 출력은 1단위 ${minLightUnit.inMilliseconds}ms '
                '(${1200 ~/ minLightUnit.inMilliseconds} WPM)보다 빠르게 '
                '재생하지 않습니다.',
                style: theme.textTheme.bodySmall,
              ),
            ),
          const SizedBox(height: 12),
          ListenableBuilder(
            listenable: _input,
            builder: (context, _) => Row(
              children: [
                Expanded(
                  child: _playing
                      ? FilledButton.icon(
                          onPressed: _stop,
                          icon: const Icon(Icons.stop),
                          label: const Text('정지'),
                        )
                      : FilledButton.icon(
                          onPressed:
                              _input.text.trim().isEmpty ||
                                  _selectedOutputs.isEmpty
                              ? null
                              : _play,
                          icon: const Icon(Icons.play_arrow),
                          label: Text('재생 (${_settings.outputWpm} WPM)'),
                        ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(onPressed: _convert, child: const Text('변환')),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed:
                      _input.text.isEmpty && _result.isEmpty && _error == null
                      ? null
                      : _clear,
                  child: const Text('지우기'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (_error != null)
            Text(_error!, style: TextStyle(color: theme.colorScheme.error))
          else
            SelectableText(
              _result,
              style: theme.textTheme.titleMedium?.copyWith(
                fontFamily: 'monospace',
              ),
            ),
        ],
      ),
    );
  }
}
