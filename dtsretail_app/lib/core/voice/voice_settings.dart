import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../features/authentication/presentation/providers/auth_providers.dart';

/// The kinds of English a phone can listen for. Empty follows the phone.
const voiceAccents = {
  'en-SG': 'Singapore',
  'en-IN': 'India',
  'en-PH': 'Philippines',
  'en-GB': 'United Kingdom',
  'en-US': 'United States',
  'en-AU': 'Australia',
  '': 'Phone language',
};

/// Device-specific, account-scoped and disabled until explicitly opted in.
class VoiceSettings {
  const VoiceSettings({this.enabled = false, this.spoken = true, this.conversation = true, this.accent = 'en-SG'});
  final bool enabled;
  final bool spoken;
  final bool conversation;

  /// A key of [voiceAccents].
  final String accent;
  VoiceSettings copyWith({bool? enabled, bool? spoken, bool? conversation, String? accent}) =>
      VoiceSettings(enabled: enabled ?? this.enabled, spoken: spoken ?? this.spoken,
          conversation: conversation ?? this.conversation, accent: accent ?? this.accent);
}

final voiceAccountProvider = Provider<String?>((ref) {
  final auth = ref.watch(authStateProvider);
  if (auth is! AuthAuthenticated) return null;
  return Uri.encodeComponent(auth.session.loginId);
});

final voiceSettingsProvider = StateNotifierProvider<VoiceSettingsController, VoiceSettings>((ref) =>
    VoiceSettingsController(ref.watch(voiceAccountProvider)));

class VoiceSettingsController extends StateNotifier<VoiceSettings> {
  VoiceSettingsController(this.account) : super(const VoiceSettings()) {
    _load();
  }
  final String? account;
  int _revision = 0;
  String get _prefix => 'bnext.voice.$account.';
  Future<void> _load() async {
    if (account == null) return;
    final revision = _revision;
    final p = await SharedPreferences.getInstance();
    if (!mounted || revision != _revision) return;
    final accent = p.getString('${_prefix}accent');
    state = VoiceSettings(accent: voiceAccents.containsKey(accent) ? accent! : 'en-SG',
        enabled: p.getBool('${_prefix}enabled') ?? false,
        spoken: p.getBool('${_prefix}spoken') ?? true,
        conversation: p.getBool('${_prefix}conversation') ?? true);
  }
  Future<void> update(VoiceSettings value) async {
    if (account == null) return;
    _revision++;
    state = value;
    final p = await SharedPreferences.getInstance();
    await p.setBool('${_prefix}enabled', value.enabled);
    await p.setBool('${_prefix}spoken', value.spoken);
    await p.setBool('${_prefix}conversation', value.conversation);
    await p.setString('${_prefix}accent', value.accent);
  }
}
