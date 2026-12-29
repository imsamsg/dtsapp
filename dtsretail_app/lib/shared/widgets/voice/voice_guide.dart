import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/voice/voice_settings.dart';

/// Phrases the guide teaches, with what each one is for. Brackets mark what
/// people replace with an item's own title or code.
const voiceGuidePhrases = [
  ('Open a page', 'Open stock pick'),
  ('Start a document', 'Create new stock count'),
  ('Check stock', 'Check stock for [title or code]'),
  ('Add an item', 'Add five [title or code]'),
  ('Change a quantity', 'Change [title or code] quantity to ten'),
  ('Take back a change', 'Undo'),
];

/// Raise the number when the guide changes enough to show it again.
String _seenKey(String account) => 'bnext.voice.$account.guide_v1';

/// Shows the guide the first time each login opens the overview on this phone.
Future<void> offerVoiceGuide(BuildContext context, WidgetRef ref) async {
  final account = ref.read(voiceAccountProvider);
  if (account == null) return;
  final prefs = await SharedPreferences.getInstance();
  if (prefs.getBool(_seenKey(account)) ?? false) return;
  // Moved on to another page or login meanwhile: offer it on the next visit.
  if (!context.mounted || !(ModalRoute.of(context)?.isCurrent ?? false)) return;
  if (ref.read(voiceAccountProvider) != account) return;
  await showVoiceGuide(context);
  await prefs.setBool(_seenKey(account), true);
}

Future<void> showVoiceGuide(BuildContext context) => showDialog<void>(
  context: context,
  barrierDismissible: false,
  builder: (_) => const VoiceGuideDialog(),
);

/// Three short steps: turn voice on, hold the button, what to say.
class VoiceGuideDialog extends StatefulWidget {
  const VoiceGuideDialog({super.key});

  @override
  State<VoiceGuideDialog> createState() => _VoiceGuideDialogState();
}

class _VoiceGuideDialogState extends State<VoiceGuideDialog> {
  static const _count = 3;
  int _step = 0;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final last = _step == _count - 1;
    return Dialog(
      insetPadding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'VOICE GUIDE · STEP ${_step + 1} OF $_count',
                style: TextStyle(color: t.primary, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: .4),
              ),
              const SizedBox(height: 14),
              // Scrolls on small phones, large text or a phone held sideways.
              Flexible(
                child: SingleChildScrollView(
                  key: ValueKey(_step),
                  child: switch (_step) {
                    0 => const _TurnOnStep(),
                    1 => const _HoldStep(),
                    _ => const _SayStep(),
                  },
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  if (_step == 0)
                    TextButton(
                      key: const Key('voice_guide_skip'),
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Skip'),
                    )
                  else
                    TextButton(onPressed: () => setState(() => _step--), child: const Text('Back')),
                  const Spacer(),
                  SizedBox(
                    width: 112,
                    child: FilledButton(
                      key: const Key('voice_guide_next'),
                      onPressed: () => last ? Navigator.pop(context) : setState(() => _step++),
                      child: Text(last ? 'Done' : 'Next'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TurnOnStep extends ConsumerWidget {
  const _TurnOnStep();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final settings = ref.watch(voiceSettingsProvider);
    return _Step(
      picture: const _VoiceButton(),
      title: 'Work by voice',
      body: 'Open pages, check stock and fill in picks and counts by speaking.',
      children: [
        Material(
          color: t.tint,
          borderRadius: BorderRadius.circular(AppRadii.card),
          clipBehavior: Clip.antiAlias,
          child: SwitchListTile(
            key: const Key('voice_guide_switch'),
            title: const Text('Turn on BNext Voice'),
            value: settings.enabled,
            onChanged: (on) => ref.read(voiceSettingsProvider.notifier).update(settings.copyWith(enabled: on)),
          ),
        ),
        const SizedBox(height: 10),
        const _Note('You can change this any time in Settings › Voice assistant.'),
      ],
    );
  }
}

class _HoldStep extends StatelessWidget {
  const _HoldStep();

  @override
  Widget build(BuildContext context) => const _Step(
    picture: _VoiceButton(ring: .7),
    title: 'Hold for 3 seconds, then speak',
    children: [
      _Numbered(1, 'Hold the round button at the bottom right until the ring is full.'),
      _Numbered(2, 'The first time, allow the microphone when your phone asks.'),
      _Numbered(3, 'Say one command. You can also type it if voice is not available.'),
    ],
  );
}

class _SayStep extends ConsumerWidget {
  const _SayStep();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    return _Step(
      title: 'What you can say',
      children: [
        for (final (use, phrase) in voiceGuidePhrases)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(use, style: TextStyle(color: t.muted, fontSize: 12)),
                Text('“$phrase”', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        _Note(
          ref.watch(voiceSettingsProvider.select((s) => s.enabled))
              ? 'Saving, removing and price changes always ask you to confirm on screen.'
              : 'Voice is off. Turn it on in Settings › Voice assistant.',
        ),
      ],
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({this.picture, required this.title, this.body, required this.children});

  final Widget? picture;
  final String title;
  final String? body;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (picture case final picture?) ...[Center(child: picture), const SizedBox(height: 16)],
      Text(title, style: Theme.of(context).textTheme.titleLarge),
      if (body case final body?) ...[
        const SizedBox(height: 6),
        Text(body, style: TextStyle(color: context.tokens.muted, fontSize: 14, height: 1.45)),
      ],
      const SizedBox(height: 14),
      ...children,
    ],
  );
}

class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: TextStyle(color: context.tokens.muted, fontSize: 13, height: 1.4));
}

class _Numbered extends StatelessWidget {
  const _Numbered(this.number, this.text);

  final int number;
  final String text;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 12,
            backgroundColor: t.tint,
            child: Text('$number', style: TextStyle(color: t.primary, fontSize: 12, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 14, height: 1.45))),
        ],
      ),
    );
  }
}

/// A picture of the floating voice button, so people know what to look for.
class _VoiceButton extends StatelessWidget {
  const _VoiceButton({this.ring = 0});

  final double ring;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: 72,
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (ring > 0) SizedBox.square(dimension: 68, child: CircularProgressIndicator(value: ring, strokeWidth: 4)),
            CircleAvatar(
              radius: 28,
              backgroundColor: scheme.primary,
              child: Icon(Icons.graphic_eq_rounded, size: 30, color: scheme.onPrimary),
            ),
          ],
        ),
      ),
    );
  }
}
