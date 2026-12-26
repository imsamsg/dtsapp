import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/services/biometric_authenticator.dart';
import '../../../../shared/widgets/app_components.dart';
import '../providers/biometric_sign_in_provider.dart';
import 'biometric_icon.dart';

/// Switch for signing in with [kind], for the settings page.
class BiometricSignInCard extends ConsumerWidget {
  const BiometricSignInCard({super.key, required this.kind});

  final BiometricKind kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final biometrics = ref.watch(biometricSignInProvider);
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: SwitchListTile(
        key: const Key('biometric_switch'),
        contentPadding: EdgeInsets.zero,
        secondary: _IconTile(kind),
        title: Text('${kind.title} sign-in', style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(
          biometrics.isOn
              ? 'On for ${biometrics.username}. Turning it off removes the saved password.'
              : 'Sign in without typing your password.',
          style: TextStyle(color: t.muted, fontSize: 12),
        ),
        value: biometrics.isOn,
        onChanged: (on) {
          if (!on) {
            ref.read(biometricSignInProvider.notifier).turnOff();
            return;
          }
          showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            useSafeArea: true,
            builder: (_) => _TurnOnSheet(kind: kind),
          );
        },
      ),
    );
  }
}

class _IconTile extends StatelessWidget {
  const _IconTile(this.kind);

  final BiometricKind kind;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: t.tint, borderRadius: BorderRadius.circular(12)),
      child: BiometricIcon(kind: kind, size: 22, color: t.primary),
    );
  }
}

/// Asks for the password, which is what gets saved for later sign-ins.
class _TurnOnSheet extends ConsumerStatefulWidget {
  const _TurnOnSheet({required this.kind});

  final BiometricKind kind;

  @override
  ConsumerState<_TurnOnSheet> createState() => _TurnOnSheetState();
}

class _TurnOnSheetState extends ConsumerState<_TurnOnSheet> {
  final _password = TextEditingController();
  bool _obscure = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _turnOn() async {
    if (_busy) return;
    if (_password.text.isEmpty) {
      setState(() => _error = 'Password is required');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await ref.read(biometricSignInProvider.notifier).turnOnWithPassword(_password.text);
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _busy = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return PopScope(
      // Closing part way would turn it on after the user backed out.
      canPop: !_busy,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 24, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                _IconTile(widget.kind),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Turn on ${widget.kind.label}', style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 2),
                      Text(
                        'Enter your password once to confirm it is you.',
                        style: TextStyle(color: t.muted, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            TextField(
              key: const Key('biometric_password_field'),
              controller: _password,
              obscureText: _obscure,
              autofocus: true,
              enabled: !_busy,
              autofillHints: const [AutofillHints.password],
              onSubmitted: (_) => _turnOn(),
              decoration: InputDecoration(
                labelText: 'Password',
                errorText: _error,
                errorMaxLines: 3,
                suffixIcon: IconButton(
                  icon: Icon(_obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                  tooltip: _obscure ? 'Show password' : 'Hide password',
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              key: const Key('biometric_turn_on_button'),
              onPressed: _busy ? null : _turnOn,
              child: Text(_busy ? 'Checking...' : 'Turn on ${widget.kind.label}'),
            ),
            const SizedBox(height: 4),
            TextButton(onPressed: _busy ? null : () => Navigator.of(context).pop(), child: const Text('Not now')),
          ],
        ),
      ),
    );
  }
}
