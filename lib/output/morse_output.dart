import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const _channel = MethodChannel('morse_converter/output');

enum MorseOutputKind { sound, vibration, screen, torch }

/// Outputs driven by platform code. The screen flash is drawn by Flutter.
abstract interface class MorseOutputDevice {
  /// Output kinds this device can play, including the screen.
  Future<Set<MorseOutputKind>> available();

  /// Starts [pattern] (on, off, on, ...) on the given non-screen outputs.
  Future<void> play(List<Duration> pattern, Set<MorseOutputKind> outputs);

  /// Called when the pattern has ended; buffered sound may still drain.
  Future<void> finish();

  /// Stops every output immediately and turns the torch off.
  Future<void> stop();
}

class PlatformMorseOutput implements MorseOutputDevice {
  const PlatformMorseOutput();

  @override
  Future<Set<MorseOutputKind>> available() async {
    Map<String, bool>? capabilities;
    try {
      capabilities = await _channel.invokeMapMethod<String, bool>(
        'capabilities',
      );
    } on MissingPluginException {
      capabilities = null;
    } on PlatformException catch (e) {
      debugPrint('Could not read output capabilities: $e');
    }
    return {
      MorseOutputKind.screen,
      if (capabilities != null) MorseOutputKind.sound,
      if (capabilities?['vibration'] ?? false) MorseOutputKind.vibration,
      if (capabilities?['torch'] ?? false) MorseOutputKind.torch,
    };
  }

  @override
  Future<void> play(List<Duration> pattern, Set<MorseOutputKind> outputs) =>
      _invoke('play', {
        'pattern': [for (final d in pattern) d.inMilliseconds],
        'sound': outputs.contains(MorseOutputKind.sound),
        'vibration': outputs.contains(MorseOutputKind.vibration),
        'torch': outputs.contains(MorseOutputKind.torch),
      });

  @override
  Future<void> finish() => _invoke('finish');

  @override
  Future<void> stop() => _invoke('stop');
}

class PlatformMorseInputTone {
  const PlatformMorseInputTone();

  /// Omitting [duration] sustains the tone until [stop].
  Future<void> start({Duration? duration}) => _invoke('startInputTone', {
    if (duration != null) 'durationMs': duration.inMilliseconds,
  });

  Future<void> stop() => _invoke('stopInputTone');
}

Future<void> _invoke(String method, [Object? arguments]) async {
  try {
    await _channel.invokeMethod<void>(method, arguments);
  } on MissingPluginException {
    // No platform outputs (tests, unsupported platforms).
  } on PlatformException catch (e) {
    debugPrint('Morse output $method failed: $e');
  }
}
