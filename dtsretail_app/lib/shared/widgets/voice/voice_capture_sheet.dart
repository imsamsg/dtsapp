import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../core/voice/voice_settings.dart';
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
    if (!mounted || _finished) return;
    final run = ++_run;
    bool current() => mounted && !_finished && run == _run;
    _wait?.cancel();
    try {
      final available = await widget.speech.start(
        accent: _accent,
        onText: (guesses, isFinal) {
          if (!current()) return;
          _heard.hear(guesses, isFinal: isFinal);
          final text = _heard.text;
          _text.value = TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
          if (text.isEmpty) return;
          _wait?.cancel();
          if (isFinal) _onPause(text);
        },
        onLevel: (value) {
          if (current()) setState(() => _level = value.isFinite ? value : 0);
        },
        onError: (error) {
          if (!current()) return;
          final language = error.contains('language_not_supported') || error.contains('language_unavailable');
          if (language && _accent.isNotEmpty) {
            // This phone cannot listen for that accent. Use its own language
            // for now and leave the saved choice alone.
            _accent = '';
            unawaited(_listen(more: more));
          } else if (_heard.text.isNotEmpty || error.contains('no_match') || error.contains('speech_timeout')) {
            _finish(_heard.text);
          } else {
            _wait?.cancel();
            _deadline?.cancel();
            setState(() { _listening = false; _message = 'Voice unavailable. Type your command or try again.'; });
          }
        },
        onDone: () {
          if (!current() || (_wait?.isActive ?? false)) return;
          // The last result can arrive just after the recording ends.
          _wait = Timer(const Duration(milliseconds: 700), () => _finish(_heard.text));
        },
      );
      if (!current()) return;
      if (!available && _heard.text.isNotEmpty) return _finish(_heard.text);
      setState(() {
        _listening = available;
        _message = !available
            ? 'Microphone or speech recognition unavailable. Type your command.'
            : more == null ? 'Listening…' : 'Keep talking, or wait a moment.';
      });
      if (!available) return;
      if (more != null) _wait = Timer(more, () => _finish(_heard.text));
      _deadline ??= Timer(const Duration(seconds: 30), () => _finish(_heard.text));
    } catch (_) {
      if (!current()) return;
      if (_heard.text.isNotEmpty) return _finish(_heard.text);
      setState(() { _listening = false; _message = 'Voice unavailable. Type your command.'; });
    }
  }

  /// The phone stops at a short pause, often in the middle of a sentence.
  void _onPause(String text) {
    final wait = _ending ? Duration.zero : voiceWaitAfter(text);
    if (wait == Duration.zero) {
      _finish(text);
    } else {
      unawaited(_listen(more: wait));
    }
  }

  Future<void> _finishSpeaking() async {
    _ending = true;
    // Paused already: everything said has been heard.
    if (_wait?.isActive ?? false) return _finish(_heard.text);
    _wait = Timer(const Duration(milliseconds: 2500), () => _finish(_heard.text));
    await widget.speech.stop();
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

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    final amplitude = _listening ? ((_level + 5) / 15).clamp(.08, 1.0).toDouble() : .08;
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
            onSubmitted: _finish),
        const SizedBox(height: 12),
        if (_listening)
          FilledButton.icon(onPressed: _finishSpeaking, icon: const Icon(Icons.stop_rounded), label: const Text('Finish speaking'))
        else
          FilledButton(onPressed: () => _finish(_text.text), child: const Text('Run command')),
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
        const Text('Try: Open stock pick · Check stock for [title or code] · Change [title or code] quantity to ten',
            textAlign: TextAlign.center),
      ]),
    ));
  }
}
