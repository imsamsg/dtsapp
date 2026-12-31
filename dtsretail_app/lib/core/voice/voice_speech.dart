import 'dart:async';
import 'dart:ui' show PlatformDispatcher;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'tiny_asr_speech.dart';
import 'voice_command.dart';

/// Single native recognition instance; no Siri/Assistant invocation, no
/// always-on microphone, no stored audio. Wake word and speaker verification
/// are intentionally not simulated by this short-utterance recognizer.
class VoiceSpeech {
  VoiceSpeech({
    bool tinyAsrEnabled = const bool.fromEnvironment('BNEXT_TINYASR'),
    SpeechToText? speech,
    FlutterTts? tts,
  }) : _tinyAsrEnabled = tinyAsrEnabled,
        _speech = speech ?? SpeechToText(),
        _tts = tts ?? FlutterTts();

  final bool _tinyAsrEnabled;
  final SpeechToText _speech;
  final FlutterTts _tts;
  final TinyAsrSpeech _tinyAsr = TinyAsrSpeech();
  Future<void> _transition = Future<void>.value();
  bool _systemCapture = false;
  bool _usingTinyAsr = false;
  bool _initialized = false;
  bool _preparing = false;

  /// True while the system may be showing its microphone permission prompt. The
  /// app turns inactive behind that prompt, which is not the user leaving.
  bool get preparing => _preparing;

  /// TinyASR supplies a complete hypothesis for the current recording.
  bool get usingTinyAsr => _usingTinyAsr;

  List<String> _phrases = const [];

  /// Hint only the generic vocabulary of the current BNext screen. Never pass
  /// private product/customer data to the system speech provider as hints.
  void configureContext(String path) => _phrases = voicePredictionPhrases(path);

  int _generation = 0;
  void Function(String)? _error;
  void Function()? _done;

  bool _shouldUseTinyAsr(String accent) {
    if (!_tinyAsrEnabled ||
        kIsWeb ||
        defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    final language = accent.isEmpty
        ? PlatformDispatcher.instance.locale.languageCode
        : accent.split(RegExp('[-_]')).first;
    return language.toLowerCase() == 'en';
  }

  /// Serialize microphone handoffs. An invalidated start may finish opening
  /// its recorder, so the next transition must wait before releasing it.
  Future<T> _serialize<T>(Future<T> Function() action) {
    final result = _transition.then((_) => action());
    _transition = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  Future<void> _releaseCapture() async {
    await _tinyAsr.cancel();
    if (_systemCapture) {
      await _speech.cancel();
      _systemCapture = false;
    }
  }

  int _invalidate() {
    _usingTinyAsr = false;
    _error = null;
    _done = null;
    return ++_generation;
  }

  /// Listens until the phone hears a pause. [onText] gets the phone's guesses,
  /// best first. [accent] is a language tag such as `en-SG`, or empty.
  Future<bool> start({
    String accent = '',
    required void Function(List<String>, bool) onText,
    required void Function(double) onLevel,
    required void Function(String) onError,
    required void Function() onDone,
  }) {
    final generation = _invalidate();
    final phrases = _phrases;
    bool isCurrent() => generation == _generation;

    return _serialize(() async {
      if (!isCurrent()) return false;
      await _releaseCapture();
      await _tts.stop();
      if (!isCurrent()) return false;

      if (_shouldUseTinyAsr(accent)) {
        _usingTinyAsr = true;
        try {
          final started = await _tinyAsr.start(
            phrases: phrases,
            onText: (text, isFinal) {
              if (isCurrent()) onText([text], isFinal);
            },
            onLevel: (level) {
              if (isCurrent()) onLevel(level);
            },
            onError: (error) {
              if (isCurrent()) {
                _usingTinyAsr = false;
                onError(error);
              }
            },
            onDone: () {
              if (isCurrent()) {
                _usingTinyAsr = false;
                onDone();
              }
            },
          );
          if (started) return isCurrent();
        } catch (_) {
          // A failed channel call can leave the capture state unknown. Release
          // it before returning the failure and keep its handle if release fails.
          _usingTinyAsr = false;
          await _tinyAsr.cancel();
          rethrow;
        }
        _usingTinyAsr = false;
        if (!isCurrent()) return false;
      }

      _error = onError;
      _done = onDone;
      if (!_initialized) {
        _preparing = true;
        try {
          _initialized = await _speech.initialize(
            onError: (e) => _error?.call(e.errorMsg),
            onStatus: (s) {
              if (s == 'done' || s == 'notListening') _done?.call();
            },
          );
        } finally {
          _preparing = false;
        }
      }
      if (!_initialized || !isCurrent()) return false;
      // Android takes the accent as it is. Only iPhone names locales its own
      // way (en_SG), so only there is the list asked for.
      final locale = defaultTargetPlatform == TargetPlatform.iOS
          ? await voiceLocaleFor(
              accent,
              () async => [for (final l in await _speech.locales()) l.localeId],
            )
          : accent;
      if (!isCurrent()) return false;
      _systemCapture = true;
      await _speech.listen(
        onResult: (r) {
          if (isCurrent()) {
            onText({
              r.recognizedWords,
              for (final w in r.alternates) w.recognizedWords,
            }.toList(), r.finalResult);
          }
        },
        onSoundLevelChange: (v) {
          if (isCurrent()) onLevel(v);
        },
        listenOptions: SpeechListenOptions(
          partialResults: true,
          cancelOnError: true,
          listenMode: ListenMode.dictation,
          listenFor: const Duration(seconds: 20),
          pauseFor: const Duration(seconds: 3),
          localeId: locale.isEmpty ? null : locale,
          contextualPhrases: phrases,
        ),
      );
      return isCurrent();
    });
  }

  Future<void> stop() {
    final generation = _generation;
    return _serialize(() async {
      if (generation != _generation) return;
      if (_systemCapture) {
        await _speech.stop();
      } else {
        await _tinyAsr.stop();
      }
    });
  }

  Future<void> cancel() {
    _invalidate();
    return _serialize(() async {
      await _releaseCapture();
      await _tts.stop();
    });
  }

  Future<void> speak(String text) async {
    final generation = _invalidate();
    Future<dynamic>? speaking;
    await _serialize(() async {
      await _releaseCapture();
      await _tts.stop();
      if (generation != _generation) return;
      await _tts.awaitSpeakCompletion(true);
      await _tts.setSpeechRate(.46);
      if (generation == _generation) speaking = _tts.speak(text);
    });
    final playback = speaking;
    if (playback != null) await playback;
  }
}

/// The recognizer's own name for [accent], or [accent] when the list is not
/// there in time. On some Android phones the list never answers, which once
/// left voice waiting before it started to listen.
Future<String> voiceLocaleFor(String accent, Future<List<String>> Function() localeIds,
    {Duration timeout = const Duration(milliseconds: 1200)}) async {
  if (accent.isEmpty) return accent;
  try {
    final available = await localeIds().timeout(timeout);
    final normalized = accent.toLowerCase().replaceAll('_', '-');
    for (final id in available) {
      if (id.toLowerCase().replaceAll('_', '-') == normalized) return id;
    }
  } catch (_) {
    // Not listed in time, or the recognizer cannot list locales.
  }
  return accent;
}

final voiceSpeechProvider = Provider<VoiceSpeech>((ref) {
  final service = VoiceSpeech();
  ref.onDispose(() => unawaited(service.cancel().catchError((Object _) {})));
  return service;
});
