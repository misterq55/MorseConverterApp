import 'package:material_ui/material_ui.dart';

import '../native/morse_converter.dart';
import 'app_settings.dart';

/// Playback mode: converts plain text to Morse code.
///
/// Vibration, sound, and light output will be added here.
class PlaybackMode extends StatefulWidget {
  const PlaybackMode({
    super.key,
    required this.converter,
    required this.settings,
  });

  final MorseConverter converter;
  final AppSettings settings;

  @override
  State<PlaybackMode> createState() => _PlaybackModeState();
}

class _PlaybackModeState extends State<PlaybackMode> {
  final _input = TextEditingController();
  String _result = '';
  String? _error;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _convert() {
    setState(() {
      try {
        _result = widget.converter.encode(
          _input.text,
          widget.settings.language,
        );
        _error = null;
      } catch (e) {
        _result = '';
        _error = '$e';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          controller: _input,
          minLines: 2,
          maxLines: 6,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            labelText: '평문 입력',
          ),
        ),
        const SizedBox(height: 12),
        FilledButton(onPressed: _convert, child: const Text('모스 부호로 변환')),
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
    );
  }
}
