import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../morse/morse_buffer.dart';
import '../morse/morse_decoding.dart';
import '../morse/morse_keyer.dart';
import '../morse/morse_units.dart';
import '../native/morse_converter.dart';
import '../output/morse_output.dart';
import 'app_settings.dart';

/// Input mode: key Morse code by touch and see it decoded live.
class InputMode extends StatefulWidget {
  const InputMode({
    super.key,
    required this.converter,
    required this.settings,
    this.active = true,
  });

  final MorseConverter converter;
  final AppSettings settings;
  final bool active;

  @override
  State<InputMode> createState() => _InputModeState();
}

class _InputModeState extends State<InputMode> {
  final _buffer = MorseBuffer();
  final _clock = Stopwatch()..start();
  final _inputTone = const PlatformMorseInputTone();
  late final MorseKeyer _keyer;
  late final AppLifecycleListener _lifecycle;
  late KeyInputMethod _inputMethod;
  bool _toneRequested = false;
  Timer? _idleTimer;
  int? _activePointer;
  String? _pressedSymbol;

  AppSettings get _settings => widget.settings;

  @override
  void initState() {
    super.initState();
    _inputMethod = _settings.inputMethod;
    _keyer = MorseKeyer(
      buffer: _buffer,
      timing: _settings.timing,
      language: _settings.language,
      autoCommit: _settings.autoCommit,
    );
    _settings.addListener(_onSettingsChanged);
    _lifecycle = AppLifecycleListener(onInactive: _onInactive);
  }

  @override
  void didUpdateWidget(InputMode oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.active && oldWidget.active && _cancelPress()) {
      _scheduleIdle();
    }
  }

  @override
  void dispose() {
    _settings.removeListener(_onSettingsChanged);
    _lifecycle.dispose();
    _idleTimer?.cancel();
    _stopTone();
    super.dispose();
  }

  void _onSettingsChanged() {
    final languageChanged = _keyer.language != _settings.language;
    if (languageChanged || _inputMethod != _settings.inputMethod) {
      _cancelPress();
    }
    if (languageChanged) _keyer.clear();
    if (!_settings.inputSound) _stopTone();
    _inputMethod = _settings.inputMethod;
    _keyer
      ..timing = _settings.timing
      ..language = _settings.language
      ..autoCommit = _settings.autoCommit;
    _scheduleIdle();
    setState(() {});
  }

  void _onInactive() {
    if (!_cancelPress()) return;
    _scheduleIdle();
    setState(() {});
  }

  bool _cancelPress() {
    _stopTone();
    if (_activePointer == null) return false;
    _keyer.cancelPress();
    _activePointer = null;
    _pressedSymbol = null;
    return true;
  }

  void _startFeedback({Duration? toneDuration}) {
    if (_settings.inputSound) {
      _toneRequested = true;
      unawaited(_inputTone.start(duration: toneDuration));
    }
    if (_settings.inputVibration) unawaited(HapticFeedback.lightImpact());
  }

  void _stopTone() {
    if (!_toneRequested) return;
    _toneRequested = false;
    unawaited(_inputTone.stop());
  }

  void _scheduleIdle() {
    _idleTimer?.cancel();
    final wait = _keyer.timeUntilNextCommit(_clock.elapsed);
    if (wait == null) return;
    _idleTimer = Timer(wait + const Duration(milliseconds: 1), _onIdle);
  }

  void _onIdle() {
    if (!mounted) return;
    if (_keyer.idle(_clock.elapsed)) setState(() {});
    _scheduleIdle();
  }

  void _onKeyDown(PointerDownEvent event) {
    if (!widget.active || _activePointer != null) return;
    _activePointer = event.pointer;
    _idleTimer?.cancel();
    _keyer.keyDown(_clock.elapsed);
    _startFeedback();
    setState(() => _pressedSymbol = 'key');
  }

  void _onKeyUp(PointerEvent event) {
    if (event.pointer != _activePointer) return;
    _activePointer = null;
    if (event is PointerCancelEvent) {
      _keyer.cancelPress();
    } else {
      _keyer.keyUp(_clock.elapsed);
    }
    _stopTone();
    _scheduleIdle();
    setState(() => _pressedSymbol = null);
  }

  void _onSymbolDown(PointerDownEvent event, String symbol) {
    if (!widget.active || _activePointer != null) return;
    _activePointer = event.pointer;
    _idleTimer?.cancel();
    _keyer.addSymbol(symbol, _clock.elapsed);
    _startFeedback(
      toneDuration: _settings.timing.units(
        symbol == '.' ? MorseUnits.dot : MorseUnits.dash,
      ),
    );
    setState(() => _pressedSymbol = symbol);
  }

  void _onSymbolUp(PointerEvent event) {
    if (event.pointer != _activePointer) return;
    _activePointer = null;
    if (event is PointerCancelEvent) _stopTone();
    _scheduleIdle();
    setState(() => _pressedSymbol = null);
  }

  void _edit(void Function() action) {
    _idleTimer?.cancel();
    action();
    setState(() {});
  }

  String _decoded() => decodeBuffer(
    _buffer,
    _settings.language,
    (morse) => widget.converter.decode(morse, _settings.language),
  );

  Future<void> _copy(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('복사했습니다')));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final decoded = _decoded();
    final language = _settings.language;
    final committedMorse = _buffer.toMorseString(
      language,
      includeCurrent: false,
    );
    final current = _buffer.currentSymbols;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (decoded.isEmpty)
                Text(
                  '키를 눌러 입력하세요',
                  style: theme.textTheme.headlineMedium?.copyWith(
                    color: theme.colorScheme.outline,
                  ),
                )
              else
                Text.rich(
                  TextSpan(
                    text: decoded,
                    children: [
                      // Cursor makes a trailing word space visible.
                      TextSpan(
                        text: '|',
                        style: TextStyle(color: theme.colorScheme.outline),
                      ),
                    ],
                  ),
                  style: theme.textTheme.headlineMedium,
                ),
              const SizedBox(height: 12),
              Text.rich(
                TextSpan(
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontFamily: 'monospace',
                  ),
                  children: [
                    TextSpan(text: committedMorse),
                    if (current.isNotEmpty) ...[
                      if (committedMorse.isNotEmpty)
                        TextSpan(
                          text: MorseBuffer.gapAfter(
                            _buffer.lastCommittedBreak,
                            language,
                          ),
                        ),
                      TextSpan(
                        text: MorseBuffer.formatLetter(current),
                        style: TextStyle(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        if (kDebugMode) _DebugPanel(keyer: _keyer, language: language),
        _EditBar(
          canEdit: !_buffer.isEmpty,
          onBackspace: () => _edit(_keyer.backspace),
          onSpace: () => _edit(_keyer.commitWord),
          onClear: () => _edit(_keyer.clear),
          onCopy: decoded.trim().isEmpty ? null : () => _copy(decoded.trim()),
        ),
        if (!_settings.autoCommit)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: current.isEmpty
                        ? null
                        : () => _edit(_keyer.commitLetter),
                    child: Text(
                      language == MorseLanguage.korean ? '자모 확정' : '글자 확정',
                    ),
                  ),
                ),
                if (language == MorseLanguage.korean) ...[
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _buffer.isEmpty
                          ? null
                          : () => _edit(_keyer.commitSyllable),
                      child: const Text('음절 확정'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          child: _inputMethod == KeyInputMethod.singleKey
              ? Center(
                  child: _KeyButton(
                    size: 200,
                    label: '탭',
                    pressed: _pressedSymbol == 'key',
                    onDown: _onKeyDown,
                    onUp: _onKeyUp,
                  ),
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    for (final symbol in const ['.', '-'])
                      _KeyButton(
                        size: 140,
                        label: symbol == '.' ? '·' : '−',
                        pressed: _pressedSymbol == symbol,
                        onDown: (e) => _onSymbolDown(e, symbol),
                        onUp: _onSymbolUp,
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _KeyButton extends StatelessWidget {
  const _KeyButton({
    required this.size,
    required this.label,
    required this.pressed,
    required this.onDown,
    required this.onUp,
  });

  final double size;
  final String label;
  final bool pressed;
  final void Function(PointerDownEvent) onDown;
  final void Function(PointerEvent) onUp;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: onDown,
      onPointerUp: onUp,
      onPointerCancel: onUp,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 40),
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: pressed ? scheme.primary : scheme.primaryContainer,
          boxShadow: pressed
              ? null
              : const [BoxShadow(blurRadius: 8, color: Color(0x33000000))],
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.displaySmall?.copyWith(
            color: pressed ? scheme.onPrimary : scheme.onPrimaryContainer,
          ),
        ),
      ),
    );
  }
}

class _EditBar extends StatelessWidget {
  const _EditBar({
    required this.canEdit,
    required this.onBackspace,
    required this.onSpace,
    required this.onClear,
    required this.onCopy,
  });

  final bool canEdit;
  final VoidCallback onBackspace;
  final VoidCallback onSpace;
  final VoidCallback onClear;
  final VoidCallback? onCopy;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          IconButton(
            tooltip: '지우기',
            onPressed: canEdit ? onBackspace : null,
            icon: const Icon(Icons.backspace_outlined),
          ),
          IconButton(
            tooltip: '띄어쓰기',
            onPressed: canEdit ? onSpace : null,
            icon: const Icon(Icons.space_bar),
          ),
          IconButton(
            tooltip: '전체 지우기',
            onPressed: canEdit ? onClear : null,
            icon: const Icon(Icons.delete_sweep_outlined),
          ),
          IconButton(
            tooltip: '복사',
            onPressed: onCopy,
            icon: const Icon(Icons.copy),
          ),
        ],
      ),
    );
  }
}

/// Development-only measurements for tuning timing on real devices.
class _DebugPanel extends StatelessWidget {
  const _DebugPanel({required this.keyer, required this.language});

  final MorseKeyer keyer;
  final MorseLanguage language;

  static String _ms(Duration d) => '${d.inMilliseconds}ms';

  @override
  Widget build(BuildContext context) {
    final t = keyer.timing;
    final press = keyer.lastPress;
    final gap = keyer.lastGap;
    final pressText = press == null
        ? '-'
        : '${_ms(press.duration)} = ${press.units.toStringAsFixed(2)}단위 → '
              '${switch (press.kind) {
                PressKind.dot => '점',
                PressKind.dash => '선',
                PressKind.ignored => '무시(오터치)',
              }}';
    final gapText = gap == null
        ? '-'
        : '${_ms(gap.duration)} = ${gap.units.toStringAsFixed(2)}단위 → '
              '${switch (gap.kind) {
                GapKind.sameLetter => '같은 글자',
                GapKind.letter => language == MorseLanguage.korean ? '자모 확정' : '글자 확정',
                GapKind.syllable => '음절 확정',
                GapKind.word => '띄어쓰기',
              }}';
    final bounds = [
      '점/선 ${_ms(t.units(t.dotDashBoundaryUnits))}',
      '글자 ${_ms(t.letterGapBoundary)}',
      if (language == MorseLanguage.korean) '음절 ${_ms(t.syllableGapBoundary)}',
      '띄어쓰기 ${_ms(t.wordGapBoundary)}',
    ].join(' · ');
    final style = Theme.of(context).textTheme.bodySmall
        ?.copyWith(fontFamily: 'monospace');
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('[측정] ${t.wpm} WPM, 1단위 ${_ms(t.unit)}', style: style),
          Text('경계: $bounds', style: style),
          Text('누름: $pressText', style: style),
          Text('뗌: $gapText', style: style),
        ],
      ),
    );
  }
}
