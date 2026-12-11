import 'dart:ffi';

import 'package:material_ui/material_ui.dart';

import 'native/morse_converter.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Morse Converter',
      theme: ThemeData(
        colorScheme: .fromSeed(seedColor: Colors.deepPurple),
      ),
      home: const MorseHomePage(title: 'Morse Converter'),
    );
  }
}

class MorseHomePage extends StatefulWidget {
  const MorseHomePage({super.key, required this.title});

  final String title;

  @override
  State<MorseHomePage> createState() => _MorseHomePageState();
}

class _MorseHomePageState extends State<MorseHomePage> {
  final _input = TextEditingController();
  MorseConverter? _converter;
  String? _loadError;
  MorseLanguage _language = MorseLanguage.english;
  bool _encodeMode = true;
  String _result = '';
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadConverter();
  }

  Future<void> _loadConverter() async {
    try {
      final converter = await MorseConverter.create(
        DynamicLibrary.open('libmorseconverter.so'),
      );
      if (!mounted) {
        converter.dispose();
        return;
      }
      setState(() => _converter = converter);
    } catch (e) {
      if (mounted) setState(() => _loadError = '$e');
    }
  }

  void _convert() {
    final converter = _converter;
    if (converter == null) return;
    setState(() {
      try {
        _result = _encodeMode
            ? converter.encode(_input.text, _language)
            : converter.decode(_input.text, _language);
        _error = null;
      } catch (e) {
        _result = '';
        _error = '$e';
      }
    });
  }

  @override
  void dispose() {
    _converter?.dispose();
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        title: Text(widget.title),
      ),
      body: _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_loadError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text('라이브러리 로드 실패: $_loadError'),
        ),
      );
    }
    if (_converter == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SegmentedButton<MorseLanguage>(
          segments: const [
            ButtonSegment(value: MorseLanguage.english, label: Text('영어')),
            ButtonSegment(value: MorseLanguage.korean, label: Text('한국어')),
          ],
          selected: {_language},
          onSelectionChanged: (s) => setState(() => _language = s.first),
        ),
        const SizedBox(height: 12),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: true, label: Text('인코딩')),
            ButtonSegment(value: false, label: Text('디코딩')),
          ],
          selected: {_encodeMode},
          onSelectionChanged: (s) => setState(() => _encodeMode = s.first),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _input,
          minLines: 2,
          maxLines: 6,
          decoration: InputDecoration(
            border: const OutlineInputBorder(),
            labelText: _encodeMode ? '텍스트 입력' : '모스 부호 입력',
          ),
        ),
        const SizedBox(height: 12),
        FilledButton(onPressed: _convert, child: const Text('변환')),
        const SizedBox(height: 16),
        if (_error != null)
          Text(_error!, style: TextStyle(color: theme.colorScheme.error))
        else
          SelectableText(_result, style: theme.textTheme.titleMedium),
      ],
    );
  }
}
