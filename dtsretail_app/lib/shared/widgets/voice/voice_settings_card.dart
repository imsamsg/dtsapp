import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/voice/voice_settings.dart';
import '../grouped_list.dart';
import 'voice_guide.dart';

/// The voice switch and, while voice is on, how it listens and answers.
/// Saved on this phone for the signed-in user.
class VoiceSettingsCard extends ConsumerWidget {
  const VoiceSettingsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final settings = ref.watch(voiceSettingsProvider);
    final controller = ref.read(voiceSettingsProvider.notifier);
    final rows = <Widget Function(RowPlace place)>[
      (place) => GroupedRow(
        key: const Key('voice_enabled_row'),
        first: place.first,
        last: place.last,
        onTap: () => controller.update(settings.copyWith(enabled: !settings.enabled)),
        child: Row(
          children: [
            _Badge(on: settings.enabled),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('BNext Voice', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(
                    settings.enabled
                        ? 'On. Hold the round button at the bottom right for 2 seconds, then speak.'
                        : 'Off. Turn on to open pages and fill in picks and counts by speaking.',
                    style: TextStyle(color: t.muted, fontSize: 12),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Switch(
              key: const Key('voice_enabled_switch'),
              value: settings.enabled,
              onChanged: (on) => controller.update(settings.copyWith(enabled: on)),
            ),
          ],
        ),
      ),
      if (settings.enabled) ...[
        (place) => LinkRow(
          place: place,
          icon: Icons.record_voice_over_outlined,
          label: 'Spoken replies',
          trailing: Switch(
            key: const Key('voice_spoken_switch'),
            value: settings.spoken,
            onChanged: (on) => controller.update(settings.copyWith(spoken: on)),
          ),
        ),
        (place) => LinkRow(
          place: place,
          icon: Icons.translate_rounded,
          label: 'Accent',
          trailing: DropdownButton<String>(
            key: const Key('voice_accent'),
            value: settings.accent,
            underline: const SizedBox.shrink(),
            borderRadius: BorderRadius.circular(AppRadii.card),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: t.muted, fontSize: 13),
            items: [
              for (final MapEntry(:key, :value) in voiceAccents.entries)
                DropdownMenuItem(value: key, child: Text(value)),
            ],
            onChanged: (v) => controller.update(settings.copyWith(accent: v)),
          ),
        ),
      ],
      (place) => LinkRow(
        key: const Key('voice_guide_again'),
        place: place,
        icon: Icons.help_outline_rounded,
        label: 'How to use voice',
        onTap: () => showVoiceGuide(context),
      ),
    ];
    return GroupedRows(itemCount: rows.length, itemBuilder: (_, index, place) => rows[index](place));
  }
}

/// The waveform in a round tile, filled when voice is on.
class _Badge extends StatelessWidget {
  const _Badge({required this.on});

  final bool on;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: 40,
      height: 40,
      decoration: BoxDecoration(shape: BoxShape.circle, color: on ? t.primary : t.tint),
      child: Icon(Icons.graphic_eq_rounded, size: 22, color: on ? Theme.of(context).colorScheme.onPrimary : t.primary),
    );
  }
}
