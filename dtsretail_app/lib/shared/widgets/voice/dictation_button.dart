import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/voice/voice_settings.dart';
import '../../../core/voice/voice_speech.dart';

/// A microphone at the end of a text box: what is said goes into [controller].
/// While listening the same spot shows a stop button. [onHeard] gets the words
/// once the phone has finished hearing them.
class DictationButton extends StatefulWidget {
  const DictationButton({super.key, required this.controller, this.onHeard});

  final TextEditingController controller;
  final ValueChanged<String>? onHeard;

  @override
  State<DictationButton> createState() => _DictationButtonState();
}

class _DictationButtonState extends State<DictationButton>
    with WidgetsBindingObserver {
  VoiceSpeech? _speech;
  bool _listening = false;
  String _words = '';
  bool _reported = false;
  int _run = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_listening || state == AppLifecycleState.resumed) return;
    if (state == AppLifecycleState.inactive && (_speech?.preparing ?? false)) {
      return;
    }
    _run++;
    setState(() => _listening = false);
    unawaited(_speech?.cancel().catchError((Object _) {}));
  }

  Future<void> _start() async {
    final run = ++_run;
    bool current() => mounted && _listening && run == _run;
    final container = ProviderScope.containerOf(context, listen: false);
    final speech = container.read(voiceSpeechProvider);
    _speech = speech;
    // The app keeps the voice settings loaded; a box on its own (as in tests)
    // does not start a sign-in check just for the accent.
    final accent = container.exists(voiceSettingsProvider) ? container.read(voiceSettingsProvider).accent : '';
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _listening = true;
      _words = '';
      _reported = false;
    });
    try {
      var tinySnapshot = false;
      final started = await speech.start(
        accent: accent,
        onText: (guesses, isFinal) {
          if (!current() || guesses.isEmpty) return;
          tinySnapshot = speech.usingTinyAsr;
          _words = guesses.first;
          widget.controller.value = TextEditingValue(
            text: _words,
            selection: TextSelection.collapsed(offset: _words.length),
          );
          if (isFinal) _end();
        },
        onLevel: (_) {},
        onError: (error) {
          if (current()) {
            _end(submit: false, message: _words.isEmpty
                ? _messageFor(error) : 'Review the text or try again.');
          }
        },
        // The last words can arrive just after the recording ends.
        onDone: () {
          if (current()) {
            Timer(const Duration(milliseconds: 600), () {
              if (current()) _end(submit: !tinySnapshot);
            });
          }
        },
      );
      if (current() && !started) _end(message: 'Speech is not available on this phone.');
    } catch (_) {
      if (current()) _end(message: 'Speech is not available on this phone.');
    }
  }

  String _messageFor(String error) => error.contains('no_match') || error.contains('speech_timeout')
      ? 'Nothing heard. Tap the microphone and speak.'
      : error.contains('permission')
      ? 'Allow the microphone for BNext in your phone settings.'
      : 'Could not listen. Try again.';

  Future<void> _stop() async {
    final run = _run;
    try {
      await _speech?.stop();
    } catch (_) {}
    // Gives the phone a moment to send what it heard.
    if (!mounted || !_listening || run != _run) return;
    Timer(const Duration(milliseconds: 900), () {
      if (run == _run) _end();
    });
  }

  void _end({String? message, bool submit = true}) {
    if (!mounted || !_listening) return;
    setState(() => _listening = false);
    if (message != null) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(message)));
    }
    final words = _words.trim();
    if (submit && words.isNotEmpty && !_reported) {
      _reported = true;
      widget.onHeard?.call(words);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_listening) unawaited(_speech?.cancel().catchError((Object _) {}));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 180),
      transitionBuilder: (child, animation) => ScaleTransition(scale: animation, child: child),
      child: _listening
          ? IconButton(
              key: const Key('dictation_stop'),
              tooltip: 'Stop listening',
              onPressed: _stop,
              icon: Icon(Icons.stop_circle_rounded, color: t.dangerFg, size: 26),
            )
          : IconButton(
              key: const Key('dictation_start'),
              tooltip: 'Speak',
              onPressed: _start,
              icon: Icon(Icons.mic_none_rounded, color: t.primary),
            ),
    );
  }
}
