import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/voice/voice_settings.dart';
import 'voice_guide.dart';

class VoiceSettingsCard extends ConsumerWidget {
  const VoiceSettingsCard({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(voiceSettingsProvider);
    final controller = ref.read(voiceSettingsProvider.notifier);
    return Card(child: Column(children: [
      SwitchListTile(
        secondary: const Icon(Icons.graphic_eq_rounded),
        title: const Text('BNext Voice'),
        subtitle: const Text('Hold the floating waveform for 3 seconds.'),
        value: settings.enabled,
        onChanged: (v) => controller.update(settings.copyWith(enabled: v)),
      ),
      const Divider(height: 1),
      ListTile(
        key: const Key('voice_guide_again'),
        leading: const Icon(Icons.help_outline_rounded),
        title: const Text('How to use voice'),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => showVoiceGuide(context),
      ),
      if (settings.enabled) ...[
        const Divider(height: 1),
        ListTile(
          title: const Text('Accent'),
          subtitle: const Text('The kind of English voice listens for.'),
          trailing: DropdownButton<String>(
            key: const Key('voice_accent'),
            value: settings.accent, underline: const SizedBox.shrink(),
            items: [for (final MapEntry(:key, :value) in voiceAccents.entries)
              DropdownMenuItem(value: key, child: Text(value))],
            onChanged: (v) => controller.update(settings.copyWith(accent: v)),
          ),
        ),
        SwitchListTile(title: const Text('Spoken responses'), value: settings.spoken,
            onChanged: (v) => controller.update(settings.copyWith(spoken: v))),
        SwitchListTile(title: const Text('Conversation mode'), subtitle: const Text('Listen again after a spoken response.'),
            value: settings.conversation, onChanged: (v) => controller.update(settings.copyWith(conversation: v))),
        const SwitchListTile(
          title: Text('Wake-up on command'),
          subtitle: Text('Unavailable until a supported on-device wake-word model is configured.'),
          value: false, onChanged: null,
        ),
        const SwitchListTile(
          title: Text('Personal voice recognition'),
          subtitle: Text('Unavailable until a validated speaker-verification model is configured.'),
          value: false, onChanged: null,
        ),
        const ListTile(
          leading: Icon(Icons.phone_android_rounded),
          title: Text('External app launch'),
          subtitle: Text('Use your device assistant to open BNext. In-app commands do not invoke it.'),
        ),
      ],
    ]));
  }
}
