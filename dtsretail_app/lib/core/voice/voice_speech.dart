import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Single native recognition instance; no Siri/Assistant invocation, no
/// always-on microphone, no stored audio. Wake word and speaker verification
/// are intentionally not simulated by this short-utterance recognizer.
class VoiceSpeech {
  final SpeechToText _speech = SpeechToText();
  final FlutterTts _tts = FlutterTts();
  bool _initialized = false;
  bool _preparing = false;

  /// True while the system may be showing its microphone permission prompt. The
  /// app turns inactive behind that prompt, which is not the user leaving.
  bool get preparing => _preparing;

  int _generation = 0;
  void Function(String)? _error;
  void Function()? _done;

  /// Listens until the phone hears a pause. [onText] gets the phone's guesses,
  /// best first. [accent] is a language tag such as `en-SG`, or empty.
  Future<bool> start({String accent = '', required void Function(List<String>, bool) onText,
      required void Function(double) onLevel, required void Function(String) onError,
      required void Function() onDone}) async {
    final generation = ++_generation;
    // Ending the recording before this one must not look like the end of it.
    _error = null;
    _done = null;
    if (_initialized && _speech.isListening) await _speech.cancel();
    await _tts.stop();
    if (generation != _generation) return false;
    _error = onError;
    _done = onDone;
    if (!_initialized) {
      _preparing = true;
      try {
        _initialized = await _speech.initialize(onError: (e) => _error?.call(e.errorMsg),
            onStatus: (s) { if (s == 'done' || s == 'notListening') _done?.call(); });
      } finally {
        _preparing = false;
      }
    }
    if (!_initialized || generation != _generation) return false;
    await _speech.listen(
      onResult: (r) { if (generation == _generation) onText([for (final w in r.alternates) w.recognizedWords], r.finalResult); },
      onSoundLevelChange: (v) { if (generation == _generation) onLevel(v); },
      listenOptions: SpeechListenOptions(
        partialResults: true, cancelOnError: true, listenMode: ListenMode.dictation,
        listenFor: const Duration(seconds: 20), pauseFor: const Duration(seconds: 3),
        localeId: accent.isEmpty ? null : accent,
      ),
    );
    return generation == _generation;
  }

  Future<void> stop() async { await _speech.stop(); }

  Future<void> cancel() async {
    _generation++;
    _error = null;
    _done = null;
    if (_initialized) await _speech.cancel();
    await _tts.stop();
  }

  Future<void> speak(String text) async {
    await cancel();
    await _tts.awaitSpeakCompletion(true);
    await _tts.setSpeechRate(.46);
    await _tts.speak(text);
  }
}

final voiceSpeechProvider = Provider<VoiceSpeech>((ref) {
  final service = VoiceSpeech();
  ref.onDispose(() => unawaited(service.cancel().catchError((Object _) {})));
  return service;
});
