import 'package:flutter_test/flutter_test.dart';
import 'package:morse_converter/morse/morse_buffer.dart';
import 'package:morse_converter/morse/morse_decoding.dart';
import 'package:morse_converter/morse/morse_keyer.dart';
import 'package:morse_converter/morse/morse_timing.dart';
import 'package:morse_converter/native/morse_converter.dart';

const en = MorseLanguage.english;
const ko = MorseLanguage.korean;

Duration ms(int v) => Duration(milliseconds: v);

/// Presses at [at] for [hold] ms and returns the release time.
Duration press(MorseKeyer k, Duration at, int hold) {
  k.keyDown(at);
  final up = at + ms(hold);
  k.keyUp(up);
  return up;
}

void main() {
  group('MorseTiming', () {
    test('12 WPM gives a 100ms unit', () {
      const t = MorseTiming();
      expect(t.unit, ms(100));
      expect(t.units(2), ms(200));
      expect(t.toUnits(ms(250)), 2.5);
    });

    test('wpm is clamped to range', () {
      expect(const MorseTiming().copyWith(wpm: 100).wpm, MorseTiming.maxWpm);
      expect(const MorseTiming().copyWith(wpm: 1).wpm, MorseTiming.minWpm);
    });
  });

  group('MorseBuffer', () {
    test('renders English letters and words', () {
      final b = MorseBuffer();
      for (final code in ['...', '---', '...']) {
        for (final s in code.split('')) {
          b.addSymbol(s);
        }
        b.commitLetter();
      }
      b.addBreak(MorseBreak.word);
      b.addSymbol('.');
      expect(b.toMorseString(en), '. . .   - - -   . . .       .');
      expect(
        b.toMorseString(en, includeCurrent: false),
        '. . .   - - -   . . .',
      );
    });

    test('renders Korean syllables with 5 spaces', () {
      final b = MorseBuffer();
      void letter(String code) {
        for (final s in code.split('')) {
          b.addSymbol(s);
        }
        b.commitLetter();
      }

      letter('.-..');
      letter('.');
      b.addBreak(MorseBreak.syllable);
      letter('.-..');
      letter('.');
      expect(b.toMorseString(ko), '. - . .   .     . - . .   .');
      expect(b.toMorseString(en), '. - . .   .   . - . .   .');
    });

    test('word break replaces syllable break and ignores repeats', () {
      final b = MorseBuffer()..addSymbol('.');
      expect(b.addBreak(MorseBreak.syllable), isTrue);
      expect(b.addBreak(MorseBreak.syllable), isFalse);
      expect(b.addBreak(MorseBreak.word), isTrue);
      expect(b.addBreak(MorseBreak.syllable), isFalse);
      expect(b.trailingBreak, MorseBreak.word);
    });

    test('leading breaks are ignored', () {
      final b = MorseBuffer();
      expect(b.addBreak(MorseBreak.word), isFalse);
      expect(b.isEmpty, isTrue);
    });

    test('backspace removes symbols, then breaks and letters', () {
      final b = MorseBuffer()
        ..addSymbol('.')
        ..commitLetter()
        ..addBreak(MorseBreak.word)
        ..addSymbol('-');
      b.backspace();
      expect(b.currentSymbols, '');
      expect(b.trailingBreak, MorseBreak.word);
      b.backspace();
      expect(b.trailingBreak, isNull);
      b.backspace();
      expect(b.isEmpty, isTrue);
      expect(b.backspace(), isFalse);
    });
  });

  group('MorseKeyer at 12 WPM', () {
    late MorseBuffer buffer;
    MorseKeyer keyer(MorseLanguage language, {bool auto = true}) {
      buffer = MorseBuffer();
      return MorseKeyer(
        buffer: buffer,
        timing: const MorseTiming(),
        language: language,
        autoCommit: auto,
      );
    }

    test('judges dot and dash at the 2-unit boundary', () {
      final k = keyer(en);
      var t = press(k, ms(0), 199);
      expect(k.lastPress!.kind, PressKind.dot);
      t = press(k, t + ms(100), 200);
      expect(k.lastPress!.kind, PressKind.dash);
      expect(buffer.currentSymbols, '.-');
    });

    test('ignores touches shorter than 30ms', () {
      final k = keyer(en);
      press(k, ms(0), 29);
      expect(k.lastPress!.kind, PressKind.ignored);
      expect(buffer.isEmpty, isTrue);
    });

    test('short gaps stay in the same letter', () {
      final k = keyer(en);
      var t = press(k, ms(0), 100);
      t = press(k, t + ms(199), 100);
      expect(k.lastGap!.kind, GapKind.sameLetter);
      expect(buffer.currentSymbols, '..');
    });

    test('English: letter at 2 units, word at 5 units', () {
      final k = keyer(en);
      final t = press(k, ms(0), 100);
      expect(k.timeUntilNextCommit(t), ms(200));
      expect(k.idle(t + ms(199)), isFalse);
      expect(k.idle(t + ms(200)), isTrue);
      expect(buffer.currentSymbols, '');
      expect(k.timeUntilNextCommit(t + ms(200)), ms(300));
      expect(k.idle(t + ms(500)), isTrue);
      expect(buffer.trailingBreak, MorseBreak.word);
      expect(k.timeUntilNextCommit(t + ms(500)), isNull);
    });

    test('Korean: jamo at 2, syllable at 4, word at 6 units', () {
      final k = keyer(ko);
      final t = press(k, ms(0), 100);
      k.idle(t + ms(200));
      expect(buffer.trailingBreak, isNull);
      expect(buffer.currentSymbols, '');
      k.idle(t + ms(400));
      expect(buffer.trailingBreak, MorseBreak.syllable);
      k.idle(t + ms(599));
      expect(buffer.trailingBreak, MorseBreak.syllable);
      k.idle(t + ms(600));
      expect(buffer.trailingBreak, MorseBreak.word);
    });

    test('a late key press catches up on missed commits', () {
      final k = keyer(ko);
      final t = press(k, ms(0), 100);
      press(k, t + ms(450), 100);
      expect(k.lastGap!.kind, GapKind.syllable);
      expect(buffer.toMorseString(ko), '.     .');
    });

    test('manual mode never commits on its own', () {
      final k = keyer(en, auto: false);
      final t = press(k, ms(0), 100);
      expect(k.timeUntilNextCommit(t), isNull);
      press(k, t + ms(5000), 100);
      expect(buffer.currentSymbols, '..');
      k.commitLetter();
      k.commitWord();
      expect(buffer.trailingBreak, MorseBreak.word);
    });

    test('two-button input measures gaps between symbols', () {
      final k = keyer(en);
      k.addSymbol('.', ms(0));
      k.addSymbol('-', ms(100));
      k.addSymbol('.', ms(400));
      expect(buffer.toMorseString(en), '. -   .');
    });
  });

  group('decodeBuffer', () {
    String fakeDecode(String morse) => switch (morse) {
      '. -' => 'A',
      '- . . .' => 'B',
      '. - . .   .' => '가',
      _ => ' ',
    };

    test('decodes letters and marks invalid ones', () {
      final b = MorseBuffer();
      for (final code in ['.-', '-...', '......']) {
        for (final s in code.split('')) {
          b.addSymbol(s);
        }
        b.commitLetter();
      }
      b.addBreak(MorseBreak.word);
      expect(decodeBuffer(b, en, fakeDecode), 'AB? ');
    });

    test('decodes Korean per syllable', () {
      final b = MorseBuffer();
      for (var i = 0; i < 2; ++i) {
        for (final code in ['.-..', '.']) {
          for (final s in code.split('')) {
            b.addSymbol(s);
          }
          b.commitLetter();
        }
        b.addBreak(MorseBreak.syllable);
      }
      expect(decodeBuffer(b, ko, fakeDecode), '가가');
    });
  });
}
