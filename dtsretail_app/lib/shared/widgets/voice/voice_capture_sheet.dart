import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../../core/voice/voice_settings.dart';
import '../../../core/voice/voice_command.dart';
import '../../../core/voice/voice_speech.dart';
import '../../../core/voice/voice_transcript.dart';

class VoiceCaptureSheet extends StatefulWidget {
  const VoiceCaptureSheet({super.key, required this.speech, this.accent = '', this.onAccentChanged});
  final VoiceSpeech speech;

  /// A key of [voiceAccents].
  final String accent;
  final ValueChanged<String>? onAccentChanged;
  @override
  State<VoiceCaptureSheet> createState() => _VoiceCaptureSheetState();
}

class _VoiceCaptureSheetState extends State<VoiceCaptureSheet> with WidgetsBindingObserver {
  final _text = TextEditingController();
  late String _accent = widget.accent;
  VoiceTranscript _heard = VoiceTranscript();
  Timer? _deadline;

  /// Runs the command unless more is said first.
  Timer? _wait;
  int _run = 0;
  bool _listening = false;
  bool _finished = false;
  bool _reviewing = false;

  /// The user tapped "Finish speaking": take the next result as it is.
  bool _ending = false;
  double _level = 0;
  String _message = 'Starting microphone…';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) unawaited(_listen()); });
  }

  /// Listens for a sentence, or with [more] for the rest of one: the command
  /// runs when nothing else is heard for that long.
  Future<void> _listen({Duration? more}) async {
    if (!mounted || _finished || _reviewing) return;
    final run = ++_run;
    bool current() => mounted && !_finished && run == _run;
    _wait?.cancel();
    try {
      final available = await widget.speech.start(
        accent: _accent,
        onText: (guesses, isFinal) {
          if (!current()) return;
          _heard.hear(
            guesses,
            isFinal: isFinal,
            wholeRecording: widget.speech.usingTinyAsr,
          );
          final text = _heard.text;
          // Rebuilds too, so the predicted command follows the words.
          setState(() => _text.value = TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length)));
          if (text.isEmpty) return;
          _wait?.cancel();
          if (isFinal && guesses.any((guess) => guess.trim().isNotEmpty)) _onPause(text);
        },
        onLevel: (value) {
          if (current()) {
            // Android reports approximately 0–10; iOS often uses negative dBFS.
            final sample = value.isFinite ? (defaultTargetPlatform == TargetPlatform.iOS
                ? ((value + 60) / 50).clamp(0.0, 1.0).toDouble()
                : (value / 10).clamp(0.0, 1.0).toDouble()) : 0.0;
            setState(() => _level = _level * .35 + sample * .65);
          }
        },
        onError: (error) {
          if (!current()) return;
          final language = error.contains('language_not_supported') || error.contains('language_unavailable');
          if (language && _accent.isNotEmpty) {
            // This phone cannot listen for that accent. Use its own language
            // for now and leave the saved choice alone.
            _accent = '';
            unawaited(_listen(more: more));
          } else if (error.contains('no_match') || error.contains('speech_timeout')) {
            _conclude();
          } else {
            _review('Voice interrupted. Review the command or try again.');
          }
        },
        onDone: () {
          if (!current() || (_wait?.isActive ?? false)) return;
          // The last result can arrive just after the recording ends.
          _wait = Timer(const Duration(milliseconds: 700), _conclude);
        },
      );
      if (!current()) return;
      if (!available) {
        return _review('Microphone or speech recognition unavailable. Type your command or try again.');
      }
      setState(() {
        _listening = available;
        _message = more == null ? 'Listening…' : 'Keep talking, or wait a moment.';
      });
      if (more != null && !_heard.hasUnfinalized && !(_wait?.isActive ?? false)) {
        _wait = Timer(more, _conclude);
      }
      _deadline ??= Timer(const Duration(seconds: 30), () => unawaited(_finishSpeaking()));
    } catch (_) {
      if (!current()) return;
      _review('Voice unavailable. Review the command or try again.');
    }
  }

  /// The phone stops at a short pause, often in the middle of a sentence.
  void _onPause(String text) {
    // A number is offered as a product, pick or count, but only once the
    // rest of it has had time to come after a pause.
    final choosing = voiceNumberChoices(text).isNotEmpty;
    if ((_heard.requiresReview && !choosing) || _heard.hasUnfinalized) return _conclude();
    // Only a final, unambiguous read-only result skips Proceed, and only
    // after a short wait for the rest of a number or a name (see _conclude).
    // Corrections like "stock pic" still go through the editable preview.
    final wait = _ending ? Duration.zero : voiceWaitAfter(text);
    if (wait == Duration.zero) {
      _conclude();
    } else {
      unawaited(_listen(more: wait));
    }
  }

  Future<void> _finishSpeaking() async {
    _ending = true;
    // Paused already: everything said has been heard.
    if (_finished || _reviewing) return;
    if ((_wait?.isActive ?? false) && !_heard.hasUnfinalized) return _conclude();
    _wait?.cancel();
    _wait = Timer(const Duration(milliseconds: 2500), _conclude);
    try {
      await widget.speech.stop();
    } catch (_) {
      _review('Voice interrupted. Review the command or try again.');
    }
  }

  /// A timeout, ambiguous recognition or edit always requires review.
  void _conclude() {
    if (_finished || _reviewing || !mounted) return;
    if (!_heard.hasUnfinalized && voiceNumberChoices(_heard.text).isNotEmpty) {
      _review('Which one is this number? Tap Use on the one you mean.');
    } else if (_heard.hasUnfinalized || _heard.requiresReview) {
      _review('Not clear. Review the command or try again.');
    } else if (_heard.text.isEmpty) {
      _finish('');
    } else if (voiceReadOnly(parseVoiceCommand(_heard.text), _heard.text)) {
      _finish(_heard.text);
    } else {
      _review('Review the recognized command before proceeding.');
    }
  }

  void _review(String message) {
    if (_finished || _reviewing || !mounted) return;
    _hold();
    setState(() {
      _reviewing = true;
      _listening = false;
      _level = 0;
      _message = message;
    });
  }

  /// Stops listening while the accent menu is open.
  void _hold() {
    _run++;
    _wait?.cancel();
    _deadline?.cancel();
    _deadline = null;
    unawaited(widget.speech.cancel().catchError((Object _) {}));
  }

  void _startOver([String? accent]) {
    if (accent != null) {
      _accent = accent;
      widget.onAccentChanged?.call(accent);
    }
    _heard = VoiceTranscript();
    _ending = false;
    _text.clear();
    setState(() {
      _reviewing = false;
      _listening = false;
      _level = 0;
      _message = 'Starting microphone…';
    });
    unawaited(_listen());
  }

  void _finish(String? value) {
    if (_finished || !mounted) return;
    _finished = true;
    _deadline?.cancel();
    _wait?.cancel();
    unawaited(widget.speech.cancel().catchError((Object _) {}));
    final route = ModalRoute.of(context);
    if (route == null || !route.isActive) return;
    // Closes the accent menu too, if it is open on top.
    Navigator.of(context)
      ..popUntil((r) => r == route)
      ..pop(value);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) return;
    if (state == AppLifecycleState.inactive && widget.speech.preparing) return;
    _finish(null);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _deadline?.cancel();
    _wait?.cancel();
    _finished = true;
    _text.dispose();
    super.dispose();
  }

  /// Runs a predicted command at once, even while still listening.
  void _use(String text) {
    if (parseVoiceCommand(text).intent == VoiceIntent.unclear) return;
    _text.text = text;
    _finish(text);
  }

  void _proceed() {
    if (_listening || parseVoiceCommand(_text.text).intent == VoiceIntent.unclear) return;
    _finish(_text.text);
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    final prediction = parseVoiceCommand(_text.text);
    final amplitude = _listening ? _level.clamp(.08, 1.0).toDouble() : .08;
    return SafeArea(child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 18, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Icon(Icons.graphic_eq_rounded, color: color),
          const SizedBox(width: 8),
          Expanded(child: Text('BNext Voice', style: Theme.of(context).textTheme.titleLarge)),
          IconButton(tooltip: 'Cancel voice', onPressed: () => _finish(null), icon: const Icon(Icons.close)),
        ]),
        const SizedBox(height: 16),
        SizedBox(height: 76, child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var i = 0; i < 21; i++)
            AnimatedContainer(
              duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 100),
              margin: const EdgeInsets.symmetric(horizontal: 2),
              width: 4, height: 6 + 60 * amplitude * (.25 + .75 * math.sin((i + 1) * .74).abs()),
              decoration: BoxDecoration(color: color.withValues(alpha: .75), borderRadius: BorderRadius.circular(4)),
            ),
        ])),
        Text(_message, textAlign: TextAlign.center),
        const SizedBox(height: 16),
        TextField(controller: _text, enabled: !_listening, textInputAction: TextInputAction.go,
            decoration: const InputDecoration(labelText: 'Command', hintText: 'Add five [title or code]'),
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _proceed()),
        const SizedBox(height: 12),
        if (_listening) ...[
          // As soon as the words make a command, it can be used without
          // waiting for the pause.
          if (prediction.intent != VoiceIntent.unclear)
            _Prediction(
              key: const Key('voice_prediction_live'),
              preview: voiceCommandPreview(prediction),
              onUse: () => _use(_text.text),
            ),
          // The app's buttons fill the width, so each takes half the row.
          Row(children: [
            Expanded(child: OutlinedButton.icon(
              key: const Key('voice_speak_again'),
              onPressed: () {
                _hold();
                _startOver();
              },
              icon: const Icon(Icons.mic_rounded), label: const Text('Speak again'))),
            const SizedBox(width: 8),
            Expanded(child: FilledButton.icon(
              onPressed: _finishSpeaking, icon: const Icon(Icons.stop_rounded), label: const Text('Finish'))),
          ]),
        ] else ...[
          if (_reviewing && _heard.requiresReview && _heard.predictions.length > 1)
            for (final option in _heard.predictions)
              _Prediction(
                key: ValueKey('voice_prediction_$option'),
                preview: voiceCommandPreview(parseVoiceCommand(option)),
                onUse: () => _use(option),
              )
          else if (_reviewing)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.auto_awesome, color: color),
              title: const Text('Predicted command'),
              subtitle: Text(voiceCommandPreview(prediction)),
            ),
          Row(children: [
            Expanded(child: OutlinedButton.icon(
              key: const Key('voice_speak_again'),
              onPressed: () => _startOver(), icon: const Icon(Icons.mic_rounded), label: const Text('Speak again'))),
            const SizedBox(width: 8),
            Expanded(child: FilledButton.icon(
              onPressed: prediction.intent == VoiceIntent.unclear ? null : _proceed,
              icon: const Icon(Icons.check), label: const Text('Proceed'),
            )),
          ]),
        ],
        const SizedBox(height: 4),
        PopupMenuButton<String>(
          key: const Key('voice_sheet_accent'), initialValue: _accent, tooltip: 'Change accent',
          onOpened: _hold, onCanceled: _startOver, onSelected: _startOver,
          itemBuilder: (_) => [for (final MapEntry(:key, :value) in voiceAccents.entries)
            PopupMenuItem(value: key, child: Text(value))],
          child: Padding(padding: const EdgeInsets.all(12), child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text('Accent: ${voiceAccents[_accent] ?? _accent}', style: TextStyle(color: color, fontWeight: FontWeight.w600)),
            Icon(Icons.arrow_drop_down_rounded, color: color),
          ])),
        ),
        const SizedBox(height: 4),
        const Text('Try Open Stock Picks, Open Stock Count, a product title or a barcode.',
            textAlign: TextAlign.center),
      ]),
    ));
  }
}

/// A predicted command with a button that runs it.
class _Prediction extends StatelessWidget {
  const _Prediction({super.key, required this.preview, required this.onUse});

  final String preview;
  final VoidCallback onUse;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: scheme.primaryContainer.withValues(alpha: .45),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
          child: Row(children: [
            Icon(Icons.auto_awesome, size: 20, color: scheme.primary),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Predicted command', style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant)),
              Text(preview, style: const TextStyle(fontWeight: FontWeight.w600)),
            ])),
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
              onPressed: onUse,
              icon: const Icon(Icons.play_arrow_rounded, size: 18),
              label: const Text('Use'),
            ),
          ]),
        ),
      ),
    );
  }
}
