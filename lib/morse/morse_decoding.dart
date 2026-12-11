import '../native/morse_converter.dart';
import 'morse_buffer.dart';

/// Decodes the committed part of [buffer] for display.
///
/// Each Korean syllable or English letter is decoded on its own so that one
/// invalid code shows as [invalidMark] instead of breaking the whole text.
String decodeBuffer(
  MorseBuffer buffer,
  MorseLanguage language,
  String Function(String morse) decode, {
  String invalidMark = '?',
}) {
  String decodeGroup(List<String> letters) {
    final morse = letters
        .map(MorseBuffer.formatLetter)
        .join(MorseBuffer.gapAfter(null, language));
    try {
      final text = decode(morse);
      return text.trim().isEmpty ? invalidMark : text;
    } on StateError {
      return invalidMark;
    }
  }

  final text = buffer
      .words(language)
      .map((word) => word.map(decodeGroup).join())
      .join(' ');
  return buffer.lastCommittedBreak == MorseBreak.word && text.isNotEmpty
      ? '$text '
      : text;
}
