import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:morse_converter/ui/app_settings.dart';
import 'package:morse_converter/ui/settings_sheet.dart';

void main() {
  testWidgets('gap timing and input feedback can be adjusted independently', (
    tester,
  ) async {
    final settings = AppSettings();
    addTearDown(settings.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => FilledButton(
              onPressed: () => showSettingsSheet(context, settings),
              child: const Text('열기'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('열기'));
    await tester.pumpAndSettle();
    expect(find.text('자동 확정 간격: 100%'), findsOneWidget);

    final sliders = find.byType(Slider);
    tester.widget<Slider>(sliders.last).onChanged!(150);
    await tester.pumpAndSettle();
    expect(find.text('자동 확정 간격: 150%'), findsOneWidget);
    expect(settings.timing.wpm, 10);
    expect(settings.timing.wordGapBoundary, const Duration(milliseconds: 1260));

    tester.widget<Slider>(sliders.first).onChanged!(12);
    await tester.pumpAndSettle();
    expect(settings.timing.wpm, 12);
    expect(settings.timing.inputGapPercent, 150);

    await tester.tap(find.text('수동'));
    await tester.pumpAndSettle();
    expect(tester.widget<Slider>(sliders.last).onChanged, isNull);

    final sound = find.widgetWithText(SwitchListTile, '입력 소리');
    final vibration = find.widgetWithText(SwitchListTile, '입력 진동');
    expect(tester.widget<SwitchListTile>(sound).value, isTrue);
    expect(tester.widget<SwitchListTile>(vibration).value, isTrue);
    await tester.ensureVisible(sound);
    await tester.tap(sound);
    await tester.pumpAndSettle();
    expect(settings.inputSound, isFalse);
    expect(settings.inputVibration, isTrue);
    await tester.ensureVisible(vibration);
    await tester.tap(vibration);
    await tester.pumpAndSettle();
    expect(settings.inputVibration, isFalse);
  });
}
