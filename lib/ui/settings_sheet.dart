import 'package:material_ui/material_ui.dart';

import '../morse/morse_timing.dart';
import 'app_settings.dart';

Future<void> showSettingsSheet(BuildContext context, AppSettings settings) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => ListenableBuilder(
      listenable: settings,
      builder: (context, _) => _SettingsSheet(settings: settings),
    ),
  );
}

class _SettingsSheet extends StatelessWidget {
  const _SettingsSheet({required this.settings});

  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    final timing = settings.timing;
    final theme = Theme.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('설정', style: theme.textTheme.titleLarge),
            const SizedBox(height: 16),
            Text(
              '입력 속도: ${timing.wpm} WPM (1단위 ${timing.unit.inMilliseconds}ms)',
              style: theme.textTheme.titleSmall,
            ),
            Slider(
              value: timing.wpm.toDouble(),
              min: MorseTiming.minWpm.toDouble(),
              max: MorseTiming.maxWpm.toDouble(),
              divisions: MorseTiming.maxWpm - MorseTiming.minWpm,
              label: '${timing.wpm}',
              onChanged: (v) => settings.wpm = v.round(),
            ),
            Text(
              '재생 속도: ${settings.outputWpm} WPM '
              '(1단위 ${1200 ~/ settings.outputWpm}ms)',
              style: theme.textTheme.titleSmall,
            ),
            Slider(
              value: settings.outputWpm.toDouble(),
              min: MorseTiming.minWpm.toDouble(),
              max: MorseTiming.maxWpm.toDouble(),
              divisions: MorseTiming.maxWpm - MorseTiming.minWpm,
              label: '${settings.outputWpm}',
              onChanged: (v) => settings.outputWpm = v.round(),
            ),
            const SizedBox(height: 8),
            Text('입력 방식', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            SegmentedButton<KeyInputMethod>(
              segments: const [
                ButtonSegment(
                  value: KeyInputMethod.singleKey,
                  label: Text('키 하나'),
                ),
                ButtonSegment(
                  value: KeyInputMethod.twoButtons,
                  label: Text('점·선 버튼'),
                ),
              ],
              selected: {settings.inputMethod},
              onSelectionChanged: (s) => settings.inputMethod = s.first,
            ),
            const SizedBox(height: 16),
            Text('글자 확정', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: true, label: Text('자동')),
                ButtonSegment(value: false, label: Text('수동')),
              ],
              selected: {settings.autoCommit},
              onSelectionChanged: (s) => settings.autoCommit = s.first,
            ),
            const SizedBox(height: 16),
            Text(
              '자동 확정 간격: ${timing.inputGapPercent}%',
              style: theme.textTheme.titleSmall,
            ),
            Slider(
              value: timing.inputGapPercent.toDouble(),
              min: MorseTiming.minInputGapPercent.toDouble(),
              max: MorseTiming.maxInputGapPercent.toDouble(),
              divisions:
                  (MorseTiming.maxInputGapPercent -
                      MorseTiming.minInputGapPercent) ~/
                  25,
              label: '${timing.inputGapPercent}%',
              onChanged: settings.autoCommit
                  ? (v) => settings.inputGapPercent = v.round()
                  : null,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('입력 소리'),
              value: settings.inputSound,
              onChanged: (v) => settings.inputSound = v,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('입력 진동'),
              value: settings.inputVibration,
              onChanged: (v) => settings.inputVibration = v,
            ),
          ],
        ),
      ),
    );
  }
}
