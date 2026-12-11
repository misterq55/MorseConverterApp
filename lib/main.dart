import 'dart:ffi';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'native/morse_converter.dart';
import 'ui/app_settings.dart';
import 'ui/input_mode.dart';
import 'ui/playback_mode.dart';
import 'ui/settings_sheet.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  final settings = await AppSettings.load();
  runApp(MyApp(settings: settings));
}

class MyApp extends StatelessWidget {
  const MyApp({super.key, required this.settings});

  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Morse Converter',
      theme: ThemeData(colorScheme: .fromSeed(seedColor: Colors.deepPurple)),
      home: MorseHomePage(title: 'Morse Converter', settings: settings),
    );
  }
}

enum _Mode { input, playback }

class MorseHomePage extends StatefulWidget {
  const MorseHomePage({super.key, required this.title, required this.settings});

  final String title;
  final AppSettings settings;

  @override
  State<MorseHomePage> createState() => _MorseHomePageState();
}

class _MorseHomePageState extends State<MorseHomePage> {
  AppSettings get _settings => widget.settings;
  MorseConverter? _converter;
  String? _loadError;
  _Mode _mode = _Mode.input;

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

  @override
  void dispose() {
    _converter?.dispose();
    _settings.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        title: Text(widget.title),
        actions: [
          IconButton(
            tooltip: '설정',
            icon: const Icon(Icons.settings),
            onPressed: () => showSettingsSheet(context, _settings),
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loadError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text('라이브러리 로드 실패: $_loadError'),
        ),
      );
    }
    final converter = _converter;
    if (converter == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return ListenableBuilder(
      listenable: _settings,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Row(
              children: [
                Expanded(
                  child: SegmentedButton<_Mode>(
                    segments: const [
                      ButtonSegment(value: _Mode.input, label: Text('입력')),
                      ButtonSegment(value: _Mode.playback, label: Text('재생')),
                    ],
                    selected: {_mode},
                    onSelectionChanged: (s) => setState(() => _mode = s.first),
                  ),
                ),
                const SizedBox(width: 12),
                SegmentedButton<MorseLanguage>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(
                      value: MorseLanguage.english,
                      label: Text('EN'),
                    ),
                    ButtonSegment(
                      value: MorseLanguage.korean,
                      label: Text('한'),
                    ),
                  ],
                  selected: {_settings.language},
                  onSelectionChanged: (s) => _settings.language = s.first,
                ),
              ],
            ),
          ),
          Expanded(
            child: IndexedStack(
              index: _mode.index,
              children: [
                InputMode(
                  converter: converter,
                  settings: _settings,
                  active: _mode == _Mode.input,
                ),
                PlaybackMode(
                  converter: converter,
                  settings: _settings,
                  active: _mode == _Mode.playback,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
