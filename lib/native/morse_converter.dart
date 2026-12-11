import 'dart:convert';
import 'dart:ffi';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:flutter/services.dart' show rootBundle;

enum MorseLanguage {
  english(0),
  korean(1);

  const MorseLanguage(this.code);

  final int code;
}

final class NativeMorseConverter extends Opaque {}

final class CodeBookRawData extends Struct {
  @Int32()
  external int id;

  external Pointer<Uint8> data;

  @Size()
  external int length;
}

typedef _NativeCreate = Int32 Function(
  Int32,
  Pointer<CodeBookRawData>,
  Size,
  Pointer<Pointer<NativeMorseConverter>>,
);
typedef _DartCreate = int Function(
  int,
  Pointer<CodeBookRawData>,
  int,
  Pointer<Pointer<NativeMorseConverter>>,
);
typedef _NativeRelease = Void Function(Pointer<NativeMorseConverter>);
typedef _DartRelease = void Function(Pointer<NativeMorseConverter>);
typedef _NativeConvert = Int32 Function(
  Pointer<NativeMorseConverter>,
  Pointer<Uint8>,
  Size,
  Pointer<Uint8>,
  Size,
  Pointer<Size>,
);
typedef _DartConvert = int Function(
  Pointer<NativeMorseConverter>,
  Pointer<Uint8>,
  int,
  Pointer<Uint8>,
  int,
  Pointer<Size>,
);

const _codeBookAssets = [
  'assets/codebooks/MorseEnglishCodeBook.json',
  'assets/codebooks/MorseKoreanCodeBook.json',
  'assets/codebooks/KoreanConsonantLetterCodeBook.json',
  'assets/codebooks/KoreanMiddleVowerLetterCodeBook.json',
  'assets/codebooks/KoreanLastConsonantLetterCodeBook.json',
  'assets/codebooks/KoreanLastJaeumLetterCodeBook.json',
  'assets/codebooks/KoreanMoeumLetterCodeBook.json',
];

class MorseConverter {
  MorseConverter._(
    this._release,
    this._encode,
    this._decode,
    this._english,
    this._korean,
  );

  static const _ok = 0;
  static const _bufferTooSmall = 4;

  final _DartRelease _release;
  final _DartConvert _encode;
  final _DartConvert _decode;
  final Pointer<NativeMorseConverter> _english;
  final Pointer<NativeMorseConverter> _korean;
  bool _disposed = false;

  static Future<MorseConverter> create(DynamicLibrary library) async {
    final createFn = library.lookupFunction<_NativeCreate, _DartCreate>(
      'native_CreateConverter',
    );
    final release = library.lookupFunction<_NativeRelease, _DartRelease>(
      'native_ReleaseConverter',
    );
    final encode = library.lookupFunction<_NativeConvert, _DartConvert>(
      'native_ConvertToMorseCode',
    );
    final decode = library.lookupFunction<_NativeConvert, _DartConvert>(
      'native_ConvertFromMorseCode',
    );

    final assets = <Uint8List>[];
    for (final path in _codeBookAssets) {
      final data = await rootBundle.load(path);
      assets.add(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
    }

    return using((arena) {
      final codeBooks = arena<CodeBookRawData>(assets.length);
      for (var i = 0; i < assets.length; ++i) {
        final bytes = arena<Uint8>(assets[i].length);
        bytes.asTypedList(assets[i].length).setAll(0, assets[i]);
        codeBooks[i]
          ..id = i
          ..data = bytes
          ..length = assets[i].length;
      }

      Pointer<NativeMorseConverter> createOne(MorseLanguage language) {
        final out = arena<Pointer<NativeMorseConverter>>();
        final status = createFn(language.code, codeBooks, assets.length, out);
        if (status != _ok || out.value.address == 0) {
          throw StateError('Morse ${language.name} create failed: $status');
        }
        return out.value;
      }

      final english = createOne(MorseLanguage.english);
      try {
        final korean = createOne(MorseLanguage.korean);
        return MorseConverter._(release, encode, decode, english, korean);
      } catch (_) {
        release(english);
        rethrow;
      }
    });
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _release(_english);
    _release(_korean);
  }

  String encode(String text, MorseLanguage language) =>
      _convert(_encode, 'encode', text, language);

  String decode(String morse, MorseLanguage language) =>
      _convert(_decode, 'decode', morse, language);

  String _convert(
    _DartConvert convert,
    String operation,
    String text,
    MorseLanguage language,
  ) {
    if (_disposed) throw StateError('MorseConverter is disposed');
    final handle = language == MorseLanguage.english ? _english : _korean;
    final bytes = utf8.encode(text);
    return using((arena) {
      final input = bytes.isEmpty
          ? nullptr.cast<Uint8>()
          : arena<Uint8>(bytes.length);
      if (bytes.isNotEmpty) {
        input.asTypedList(bytes.length).setAll(0, bytes);
      }
      final outputSize = arena<Size>();

      final queryStatus = convert(
        handle,
        input,
        bytes.length,
        nullptr.cast<Uint8>(),
        0,
        outputSize,
      );
      if (queryStatus == _ok) return '';
      if (queryStatus != _bufferTooSmall) {
        throw StateError('Morse $operation size query failed: $queryStatus');
      }

      final capacity = outputSize.value;
      final output = arena<Uint8>(capacity);
      final status = convert(
        handle,
        input,
        bytes.length,
        output,
        capacity,
        outputSize,
      );
      if (status != _ok) {
        throw StateError('Morse $operation failed: $status');
      }
      return utf8.decode(output.asTypedList(outputSize.value));
    });
  }
}
