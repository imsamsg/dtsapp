import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../core/voice/voice_speech.dart';

class VoiceCaptureSheet extends StatefulWidget {
  const VoiceCaptureSheet({super.key, required this.speech});
  final VoiceSpeech speech;
  @override
  State<VoiceCaptureSheet> createState() => _VoiceCaptureSheetState();
}

class _VoiceCaptureSheetState extends State<VoiceCaptureSheet> with WidgetsBindingObserver {
  final _text = TextEditingController();
  Timer? _deadline;
  Timer? _finalWait;
  bool _listening = false;
  bool _finished = false;
  double _level = 0;
  String _message = 'Starting microphone…';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) unawaited(_listen()); });
  }

  Future<void> _listen() async {
    if (!mounted || _finished) return;
    try {
      final available = await widget.speech.start(
        onText: (text, finalResult) {
          if (!mounted || _finished) return;
          _text.value = TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
          if (finalResult && text.trim().isNotEmpty) {
            // Final recognition, not a partial transcript, is the command.
            _finish(text);
          }
        },
        onLevel: (value) {
          if (mounted && !_finished) setState(() => _level = value.isFinite ? value : 0);
        },
        onError: (error) {
          if (!mounted || _finished) return;
          if (error.contains('no_match') || error.contains('speech_timeout')) {
            _finish('');
          } else {
            setState(() { _listening = false; _message = 'Voice unavailable. Type your command or try again.'; });
            _deadline?.cancel();
          }
        },
        onDone: () {
          if (!mounted || _finished) return;
          // Give native recognition a brief opportunity to deliver its final
          // result; do not execute a partial transcript if it never arrives.
          _finalWait?.cancel();
          _finalWait = Timer(const Duration(milliseconds: 700), () {
            if (mounted && !_finished) _finish('');
          });
        },
      );
      if (!mounted || _finished) return;
      setState(() {
        _listening = available;
        _message = available ? 'Listening…' : 'Microphone or speech recognition unavailable. Type your command.';
      });
      if (available) _deadline = Timer(const Duration(seconds: 16), () {
        if (mounted && !_finished) _finish('');
      });
    } catch (_) {
      if (mounted && !_finished) setState(() { _listening = false; _message = 'Voice unavailable. Type your command.'; });
    }
  }

  void _finish(String? value) {
    if (_finished || !mounted) return;
    _finished = true;
    _deadline?.cancel();
    _finalWait?.cancel();
    unawaited(widget.speech.cancel().catchError((Object _) {}));
    if (ModalRoute.of(context)?.isCurrent ?? false) Navigator.pop(context, value);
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
    _finalWait?.cancel();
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
          FilledButton.icon(onPressed: () async {
            await widget.speech.stop();
          }, icon: const Icon(Icons.stop_rounded), label: const Text('Finish speaking'))
        else
          FilledButton(onPressed: () => _finish(_text.text), child: const Text('Run command')),
        const SizedBox(height: 8),
        const Text('Try: Open stock pick · Check stock for [title or code] · Change [title or code] quantity to ten',
            textAlign: TextAlign.center),
      ]),
    ));
  }
}
