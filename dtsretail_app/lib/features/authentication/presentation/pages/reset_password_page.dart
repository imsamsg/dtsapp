import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/api/api_exception.dart';
import '../../domain/entities/login_challenge.dart';
import '../providers/auth_providers.dart';
import '../providers/biometric_sign_in_provider.dart';

/// Mandatory resets prove an editable email. Recovery always uses the email on file.
class ResetPasswordPage extends ConsumerStatefulWidget {
  const ResetPasswordPage({super.key, required this.username, this.challenge, this.savedEmail});
  final String username;
  final LoginChallenge? challenge;
  final String? savedEmail;

  @override
  ConsumerState<ResetPasswordPage> createState() => _ResetPasswordPageState();
}

class _ResetPasswordPageState extends ConsumerState<ResetPasswordPage> {
  final _email = TextEditingController();
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _totp = TextEditingController();
  Timer? _timer;
  DateTime? _deadline;
  String? _error;
  String? _recoveryToken;
  bool _verified = false;
  bool _needsTotp = false;
  bool _busy = false;
  bool _visible = false;
  int _seconds = 0;

  bool get _forced => widget.challenge is PasswordResetChallenge;
  bool get _authenticator => widget.challenge is AuthenticatorChallenge;
  bool get _sent => _deadline != null;
  bool get _emailValid => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(_email.text.trim());
  bool get _strong =>
      _password.text.length >= 8 &&
      RegExp('[A-Z]').hasMatch(_password.text) &&
      RegExp(r'[0-9\W_]').hasMatch(_password.text);
  bool get _totpValid => RegExp(r'^(\d{6}|[a-zA-Z0-9]{5}-?[a-zA-Z0-9]{5})$').hasMatch(_totp.text.trim());
  String get _time => '${_seconds ~/ 60}:${(_seconds % 60).toString().padLeft(2, '0')}';

  @override
  void dispose() {
    _timer?.cancel();
    for (final field in [_email, _code, _password, _confirm, _totp]) {
      field.dispose();
    }
    super.dispose();
  }

  void _clearProof() {
    _timer?.cancel();
    _deadline = null;
    _verified = _visible = _needsTotp = false;
    _error = _recoveryToken = null;
    _seconds = 0;
    for (final field in [_code, _password, _confirm, _totp]) {
      field.clear();
    }
  }

  bool _expired() => _deadline != null && !_deadline!.isAfter(DateTime.now());

  void _tick() {
    if (!mounted || _deadline == null) return;
    setState(() {
      if (_expired()) {
        _clearProof();
        _error = 'Verification expired. Select Send Code to try again.';
      } else {
        _seconds = (_deadline!.difference(DateTime.now()).inMilliseconds / 1000).ceil();
      }
    });
  }

  void _start(DateTime deadline) {
    _timer?.cancel();
    _deadline = deadline;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    _tick();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    if (_expired()) {
      _tick();
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e is UnauthorizedException && !_authenticator || e.message.contains('code has expired')) {
        _clearProof();
      }
      _error = e is UnauthorizedException && _authenticator
          ? 'Check your code or sign in again if the session expired.'
          : e.message;
    } catch (_) {
      if (mounted) _error = 'Could not complete this step. Please try again.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _send() => _run(() async {
    final api = ref.read(authRemoteDatasourceProvider);
    final challenge = widget.challenge;
    late final DateTime expiry;
    if (challenge is PasswordResetChallenge) {
      expiry = await api.resetEmailCode(challenge.token, _email.text.trim());
    } else {
      await api.sendRecoveryCode(widget.username);
      expiry = DateTime.now().add(const Duration(minutes: 10));
    }
    if (!mounted) return;
    _clearProof();
    _start(expiry);
  });

  Future<void> _verify() => _run(() async {
    final api = ref.read(authRemoteDatasourceProvider);
    final challenge = widget.challenge;
    final current = _deadline;
    if (challenge is PasswordResetChallenge) {
      final expiry = await api.resetEmailCode(challenge.token, _email.text.trim(), code: _code.text);
      if (!mounted || current != _deadline) return;
      _verified = true;
      _start(expiry.isBefore(current!) ? expiry : current);
    } else {
      final result = await api.verifyRecoveryCode(widget.username, _code.text);
      if (!mounted || current != _deadline) return;
      _recoveryToken = result.token;
      _needsTotp = result.needsTotp;
      _verified = true;
      _start(DateTime.now().add(const Duration(minutes: 15)));
    }
  });

  Future<void> _finish() => _run(() async {
    final challenge = widget.challenge;
    final biometrics = ref.read(biometricSignInProvider);
    final saved = biometrics.username?.toLowerCase() == widget.username.toLowerCase()
        ? ref.read(biometricSignInProvider.notifier)
        : null;
    if (challenge != null) {
      await ref
          .read(authStateProvider.notifier)
          .finishChallenge(
            challenge,
            _authenticator ? _totp.text.trim() : _code.text,
            email: _email.text.trim(),
            password: _password.text,
          );
    } else {
      await ref
          .read(authRemoteDatasourceProvider)
          .recoverPassword(_recoveryToken!, _password.text, _needsTotp ? _totp.text.trim() : null);
    }
    if (!_authenticator && saved != null) await saved.turnOff();
    if (mounted && challenge == null) Navigator.of(context).pop(true);
  });

  void _cancel() {
    if (widget.challenge == null) {
      Navigator.of(context).pop(false);
    } else {
      ref.read(authStateProvider.notifier).cancelChallenge();
    }
  }

  Widget _field(TextEditingController controller, String label, {bool secret = false, bool digits = false}) {
    final email = controller == _email;
    return TextField(
      controller: controller,
      enabled: !_busy,
      obscureText: secret && !_visible,
      autocorrect: false,
      enableSuggestions: false,
      keyboardType: email
          ? TextInputType.emailAddress
          : digits
          ? TextInputType.number
          : TextInputType.text,
      autofillHints: email
          ? const [AutofillHints.email]
          : digits
          ? const [AutofillHints.oneTimeCode]
          : secret
          ? const [AutofillHints.newPassword]
          : null,
      inputFormatters: digits ? [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)] : null,
      onChanged: (_) => setState(() {
        if (email) _clearProof();
        _error = null;
      }),
      decoration: InputDecoration(
        labelText: label,
        suffixIcon: email && _verified ? const Icon(Icons.check_circle, color: Colors.green) : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final recovery = widget.challenge == null;
    final ready = _authenticator
        ? _totpValid
        : _verified && _strong && _password.text == _confirm.text && (!_needsTotp || _totpValid);
    return PopScope(
      canPop: recovery && !_busy,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && !_busy && !recovery) _cancel();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: BackButton(onPressed: _busy ? () {} : _cancel),
          title: Text(_authenticator ? 'Verify sign-in' : 'Reset password'),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: AutofillGroup(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 14,
                    children: [
                      Row(
                        children: [
                          Icon(_authenticator ? Icons.security : Icons.lock_reset, color: theme.colorScheme.primary),
                          const SizedBox(width: 10),
                          Expanded(child: Text(widget.username, style: theme.textTheme.titleMedium)),
                        ],
                      ),
                      if (_forced) ...[
                        Text('Verify your email before setting a new password.', style: theme.textTheme.bodyMedium),
                        _field(_email, 'Email address'),
                      ],
                      if (recovery)
                        Text(
                          widget.savedEmail?.isNotEmpty == true
                              ? 'Use the code sent to ${widget.savedEmail} to reset your password.'
                              : 'Request a code at the verified email address on your account.',
                        ),
                      if (!_verified && !_authenticator) ...[
                        if (_sent) ...[
                          _field(_code, '6-digit verification code', digits: true),
                          Text('Code expires in $_time', style: theme.textTheme.bodySmall),
                        ],
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: _busy || (_forced && !_emailValid) || (_sent && (_forced || _seconds > 540))
                                    ? null
                                    : _send,
                                child: const Text('Send Code'),
                              ),
                            ),
                            if (_sent) ...[
                              const SizedBox(width: 12),
                              Expanded(
                                child: FilledButton(
                                  onPressed: !_busy && _code.text.length == 6 ? _verify : null,
                                  child: const Text('Verify'),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                      if (_verified) ...[
                        Row(
                          children: [
                            const Icon(Icons.check_circle_outline, color: Colors.green, size: 20),
                            const SizedBox(width: 6),
                            const Text('Email verified'),
                            const Spacer(),
                            Text(_time, style: theme.textTheme.bodySmall),
                          ],
                        ),
                        _field(_password, 'New password', secret: true),
                        Text(
                          '8+ characters, an uppercase letter and a number or symbol.',
                          style: theme.textTheme.bodySmall?.copyWith(color: _strong ? Colors.green : null),
                        ),
                        _field(_confirm, 'Confirm password', secret: true),
                        if (_confirm.text.isNotEmpty && _password.text != _confirm.text)
                          Text('Passwords do not match.', style: TextStyle(color: theme.colorScheme.error)),
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          controlAffinity: ListTileControlAffinity.leading,
                          title: const Text('Show passwords'),
                          value: _visible,
                          onChanged: (value) => setState(() => _visible = value == true),
                        ),
                      ],
                      if (_authenticator || _needsTotp) _field(_totp, 'Authenticator or recovery code'),
                      if (_error != null)
                        Semantics(
                          liveRegion: true,
                          child: Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
                        ),
                      if (_busy) const LinearProgressIndicator(),
                      if (_verified || _authenticator)
                        FilledButton(
                          onPressed: ready && !_busy ? _finish : null,
                          child: Text(_authenticator ? 'Verify sign-in' : 'Reset password'),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
