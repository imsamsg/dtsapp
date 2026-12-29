import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme/app_theme.dart';
import 'profile_api.dart';

/// Opens a sheet that rises with the keyboard. Returns true when it saved.
Future<bool> showProfileSheet(BuildContext context, Widget sheet) async {
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 20), child: sheet),
    ),
  );
  return saved ?? false;
}

class _SheetFrame extends StatelessWidget {
  const _SheetFrame({
    required this.icon,
    required this.title,
    required this.message,
    required this.children,
    required this.action,
    required this.busy,
    required this.error,
    required this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final List<Widget> children;
  final String action;
  final bool busy;
  final String? error;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: t.tint, borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, color: t.primary, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(title, style: Theme.of(context).textTheme.titleLarge)),
          ],
        ),
        const SizedBox(height: 10),
        Text(message, style: TextStyle(color: t.muted, fontSize: 13, height: 1.4)),
        const SizedBox(height: 16),
        ...children,
        if (error case final error?) ...[
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.error_outline_rounded, size: 18, color: t.dangerFg),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  error,
                  key: const Key('sheet_error'),
                  style: TextStyle(color: t.dangerFg, fontSize: 13),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 18),
        FilledButton(
          key: const Key('sheet_action'),
          onPressed: busy ? null : onAction,
          child: busy
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.4))
              : Text(action),
        ),
      ],
    );
  }
}

String _message(Object error) => error.toString().replaceFirst('Exception: ', '');

/// Change the account email: send a code to the new address, then type it back.
class EmailSheet extends ConsumerStatefulWidget {
  const EmailSheet({super.key, required this.current});

  final String current;

  @override
  ConsumerState<EmailSheet> createState() => _EmailSheetState();
}

class _EmailSheetState extends ConsumerState<EmailSheet> {
  late final _email = TextEditingController(text: widget.current);
  final _code = TextEditingController();
  bool _codeSent = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() work) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await work();
    } catch (error) {
      if (mounted) setState(() => _error = _message(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _submit() {
    final email = _email.text.trim();
    final api = ref.read(profileApiProvider);
    if (!_codeSent) {
      if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
        setState(() => _error = 'Enter an email such as name@example.com');
        return;
      }
      _run(() async {
        await api.sendEmailCode(email);
        if (mounted) setState(() => _codeSent = true);
      });
      return;
    }
    final code = _code.text.trim();
    if (code.length != 6) {
      setState(() => _error = 'Enter the 6-digit code from the email');
      return;
    }
    _run(() async {
      await api.verifyEmail(email, code);
      if (mounted) Navigator.of(context).pop(true);
    });
  }

  @override
  Widget build(BuildContext context) => _SheetFrame(
    icon: Icons.mail_outline_rounded,
    title: 'Change email',
    message: _codeSent
        ? 'We sent a 6-digit code to ${_email.text.trim()}. Type it here to save the address.'
        : 'Password reset codes go to this address. We send a code to check it first.',
    action: _codeSent ? 'Verify and save' : 'Send code',
    busy: _busy,
    error: _error,
    onAction: _submit,
    children: [
      TextField(
        key: const Key('email_field'),
        controller: _email,
        enabled: !_codeSent,
        keyboardType: TextInputType.emailAddress,
        autofillHints: const [AutofillHints.email],
        decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.alternate_email_rounded)),
      ),
      if (_codeSent) ...[
        const SizedBox(height: 12),
        TextField(
          key: const Key('code_field'),
          controller: _code,
          autofocus: true,
          keyboardType: TextInputType.number,
          maxLength: 6,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          autofillHints: const [AutofillHints.oneTimeCode],
          decoration: const InputDecoration(labelText: 'Code', counterText: '', prefixIcon: Icon(Icons.pin_outlined)),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: _busy ? null : () => setState(() => _codeSent = false),
            child: const Text('Use another email'),
          ),
        ),
      ],
    ],
  );
}

/// Set or clear the contact phone.
class PhoneSheet extends ConsumerStatefulWidget {
  const PhoneSheet({super.key, required this.current});

  final String current;

  @override
  ConsumerState<PhoneSheet> createState() => _PhoneSheetState();
}

class _PhoneSheetState extends ConsumerState<PhoneSheet> {
  late final _phone = TextEditingController(text: widget.current);
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final phone = _phone.text.trim();
    final digits = phone.replaceAll(RegExp(r'\D'), '').length;
    if (phone.isNotEmpty && (digits < 6 || digits > 15 || !RegExp(r'^\+?[0-9 ()\-.]+$').hasMatch(phone))) {
      setState(() => _error = 'Enter a phone number of 6 to 15 digits, such as +65 9123 4567');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(profileApiProvider).setPhone(phone);
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) setState(() => _error = _message(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => _SheetFrame(
    icon: Icons.phone_outlined,
    title: 'Phone number',
    message: 'So the team can reach you. Leave it empty to remove it.',
    action: 'Save',
    busy: _busy,
    error: _error,
    onAction: _save,
    children: [
      TextField(
        key: const Key('phone_field'),
        controller: _phone,
        autofocus: true,
        keyboardType: TextInputType.phone,
        autofillHints: const [AutofillHints.telephoneNumber],
        decoration: const InputDecoration(
          labelText: 'Phone',
          hintText: '+65 9123 4567',
          prefixIcon: Icon(Icons.call_outlined),
        ),
      ),
    ],
  );
}

/// Change the password, typing the current one first.
class PasswordSheet extends ConsumerStatefulWidget {
  const PasswordSheet({super.key});

  @override
  ConsumerState<PasswordSheet> createState() => _PasswordSheetState();
}

class _PasswordSheetState extends ConsumerState<PasswordSheet> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _again = TextEditingController();
  bool _busy = false;
  bool _show = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _again.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_current.text.isEmpty || _next.text.isEmpty) {
      setState(() => _error = 'Fill in your current and new password');
      return;
    }
    if (_next.text != _again.text) {
      setState(() => _error = 'The new passwords are not the same');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(profileApiProvider).changePassword(current: _current.text, next: _next.text);
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) setState(() => _error = _message(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget field(Key key, TextEditingController controller, String label) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        key: key,
        controller: controller,
        obscureText: !_show,
        decoration: InputDecoration(labelText: label, prefixIcon: const Icon(Icons.lock_outline_rounded)),
      ),
    );
    return _SheetFrame(
      icon: Icons.lock_reset_rounded,
      title: 'Change password',
      message: 'Use one you do not use anywhere else.',
      action: 'Change password',
      busy: _busy,
      error: _error,
      onAction: _save,
      children: [
        field(const Key('current_password'), _current, 'Current password'),
        field(const Key('new_password'), _next, 'New password'),
        field(const Key('again_password'), _again, 'New password again'),
        CheckboxListTile(
          value: _show,
          onChanged: (value) => setState(() => _show = value ?? false),
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          dense: true,
          title: const Text('Show passwords'),
        ),
      ],
    );
  }
}
