import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/storage/remembered_username_storage.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../../../core/services/biometric_authenticator.dart';
import '../providers/auth_providers.dart';
import 'reset_password_page.dart';
import '../providers/biometric_sign_in_provider.dart';
import '../widgets/biometric_icon.dart';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _rememberMe = false;
  bool _useBiometrics = false;
  String? _biometricMessage;

  /// Who signed in here last, when they asked to be remembered.
  String? _rememberedUser;

  /// Set once someone else wants to sign in.
  bool _isOtherUser = false;

  @override
  void initState() {
    super.initState();
    _loadRememberedUsername();
  }

  Future<void> _loadRememberedUsername() async {
    final storage = await ref.read(rememberedUsernameStorageProvider.future);
    final saved = storage.read();
    if (saved != null && mounted) {
      setState(() {
        _rememberedUser = saved;
        _usernameController.text = saved;
        _rememberMe = true;
      });
    }
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  /// The user this phone expects, who then needs no username field.
  String? _returningUser(BiometricSignInState biometrics) =>
      _isOtherUser ? null : (biometrics.isOn ? biometrics.username : _rememberedUser);

  void _useOtherUser() => setState(() {
    _isOtherUser = true;
    _rememberMe = false;
    _useBiometrics = false;
    _biometricMessage = null;
    _usernameController.clear();
    _passwordController.clear();
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final authState = ref.watch(authStateProvider);
    if (authState is AuthChallenged) {
      final challenge = authState.challenge;
      return ResetPasswordPage(key: ObjectKey(challenge), username: challenge.loginId, challenge: challenge);
    }
    final isLoading = authState is AuthLoading;
    final errorMessage = _biometricMessage ?? (authState is AuthUnauthenticated ? authState.errorMessage : null);
    final biometrics = ref.watch(biometricSignInProvider);
    final returningUser = _returningUser(biometrics);
    final offersBiometrics = returningUser != null && biometrics.isOn;

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 32, 24, 16),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: (constraints.maxHeight - 48).clamp(0, double.infinity)),
              child: Center(
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Form(
                    key: _formKey,
                    child: AutofillGroup(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const _Brand(),
                          const SizedBox(height: 36),
                          _Welcome(username: returningUser),
                          const SizedBox(height: 20),
                          if (errorMessage != null) ...[
                            BannerCard(
                              tone: AppTone.danger,
                              icon: Icons.error_outline_rounded,
                              title: errorMessage,
                            ),
                            const SizedBox(height: 16),
                          ],
                          if (offersBiometrics) ...[
                            FilledButton(
                              key: const Key('biometric_login_button'),
                              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                              onPressed: isLoading ? null : _signInWithBiometrics,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  BiometricIcon(kind: biometrics.kind!, color: Colors.white),
                                  const SizedBox(width: 12),
                                  Flexible(child: Text(biometrics.kind!.signInLabel)),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                const Expanded(child: Divider()),
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 12),
                                  child: Text('or use your password', style: TextStyle(color: t.muted, fontSize: 13)),
                                ),
                                const Expanded(child: Divider()),
                              ],
                            ),
                            const SizedBox(height: 16),
                          ],
                          if (returningUser == null) ...[
                            TextFormField(
                              key: const Key('username_field'),
                              controller: _usernameController,
                              autofillHints: const [AutofillHints.username],
                              textInputAction: TextInputAction.next,
                              decoration: const InputDecoration(
                                labelText: 'Username',
                                suffixIcon: Icon(Icons.person_outline_rounded),
                              ),
                              validator: (value) => (value == null || value.isEmpty) ? 'Username is required' : null,
                            ),
                            const SizedBox(height: 12),
                          ],
                          TextFormField(
                            key: const Key('password_field'),
                            controller: _passwordController,
                            obscureText: _obscurePassword,
                            autofillHints: const [AutofillHints.password],
                            textInputAction: TextInputAction.done,
                            onFieldSubmitted: (_) {
                              if (!isLoading) _submit();
                            },
                            decoration: InputDecoration(
                              labelText: 'Password',
                              suffixIcon: IconButton(
                                key: const Key('password_visibility_toggle'),
                                icon: Icon(_obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                                tooltip: _obscurePassword ? 'Show password' : 'Hide password',
                                onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                              ),
                            ),
                            validator: (value) => (value == null || value.isEmpty) ? 'Password is required' : null,
                          ),
                          const SizedBox(height: 8),
                          if (returningUser == null)
                            _CheckRow(
                              boxKey: const Key('remember_me_checkbox'),
                              label: 'Remember username',
                              value: _rememberMe,
                              onChanged: (value) => setState(() => _rememberMe = value),
                            ),
                          if (biometrics.isAvailable && !biometrics.isOn)
                            _CheckRow(
                              boxKey: const Key('biometric_checkbox'),
                              label: 'Use ${biometrics.kind!.label} next time',
                              value: _useBiometrics,
                              onChanged: (value) => setState(() => _useBiometrics = value),
                            ),
                          const SizedBox(height: 8),
                          FilledButton(
                            key: const Key('login_button'),
                            // Second choice while the button above is offered.
                            style: offersBiometrics
                                ? FilledButton.styleFrom(backgroundColor: t.tint, foregroundColor: t.primary)
                                : null,
                            onPressed: isLoading ? null : _submit,
                            child: isLoading
                                ? Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      SizedBox(
                                        height: 18,
                                        width: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: offersBiometrics ? t.primary : Colors.white,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      const Text('Signing in…'),
                                    ],
                                  )
                                : const Text('Sign in'),
                          ),
                          TextButton(
                            onPressed: isLoading ? null : () => _recover(returningUser),
                            child: const Text('Forgot password?'),
                          ),
                          if (returningUser != null) ...[
                            const SizedBox(height: 12),
                            TextButton(
                              key: const Key('other_user_button'),
                              onPressed: isLoading ? null : _useOtherUser,
                              child: const Text('Use a different user'),
                            ),
                          ],
                          const SizedBox(height: 24),
                          Text(
                            'Need access? Contact your administrator',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: t.muted, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _signInWithBiometrics() async {
    FocusScope.of(context).unfocus();
    setState(() => _biometricMessage = null);
    final username = ref.read(biometricSignInProvider).username;
    final message = await ref.read(biometricSignInProvider.notifier).signIn();
    if (!mounted || message == null) return;
    setState(() {
      _biometricMessage = message;
      // Turned off after a refused password: the username stays filled in.
      if (!ref.read(biometricSignInProvider).isOn) _usernameController.text = username ?? '';
    });
  }

  Future<void> _recover(String? returningUser) async {
    final username = returningUser ?? _usernameController.text.trim();
    if (username.isEmpty) {
      setState(() => _biometricMessage = 'Enter your username first.');
      return;
    }
    final reset = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => ResetPasswordPage(username: username),
    ));
    if (mounted && reset == true) {
      _passwordController.clear();
      setState(() => _biometricMessage = null);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Password reset. Sign in with your new password.')));
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();

    setState(() => _biometricMessage = null);

    // Held here because signing in replaces this page.
    final biometrics = ref.read(biometricSignInProvider.notifier);
    if (_useBiometrics) {
      final result = await biometrics.confirmOwner();
      if (!mounted) return;
      if (result != BiometricResult.confirmed) {
        setState(() {
          _useBiometrics = false;
          _biometricMessage = result == BiometricResult.lockedOut
              ? BiometricSignInNotifier.lockedOutMessage
              : '${ref.read(biometricSignInProvider).kind?.title} not confirmed. Tap Sign in to continue without it.';
        });
        return;
      }
    }

    final username = _returningUser(ref.read(biometricSignInProvider)) ?? _usernameController.text.trim();
    final password = _passwordController.text;
    final useBiometrics = _useBiometrics;
    await ref
        .read(authStateProvider.notifier)
        .login(username: username, password: password);

    if (!mounted) return;
    if (ref.read(authStateProvider) is AuthChallenged) {
      _passwordController.clear();
      _useBiometrics = false;
      return;
    }
    if (ref.read(authStateProvider) is AuthAuthenticated) {
      final storage = await ref.read(rememberedUsernameStorageProvider.future);
      if (_rememberMe) {
        await storage.save(username);
      } else {
        await storage.clear();
      }
      if (useBiometrics) await biometrics.turnOn(username: username, password: password);
    }
  }
}

class _Brand extends StatelessWidget {
  const _Brand();

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Row(
      children: [
        Image.asset('assets/images/bnext_logo.png', width: 40, height: 40),
        const SizedBox(width: 12),
        Text(
          'DTS Retail',
          style: TextStyle(
            color: t.text,
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _Welcome extends StatelessWidget {
  const _Welcome({required this.username});

  /// Null when anyone may sign in.
  final String? username;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final name = username;
    return Row(
      children: [
        if (name != null) ...[
          CircleAvatar(
            radius: 24,
            backgroundColor: t.tint,
            child: Text(
              name.characters.first.toUpperCase(),
              style: TextStyle(color: t.primary, fontSize: 18, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: 14),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Welcome back', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 2),
              Text(
                name == null ? 'Sign in with your warehouse account.' : 'Signing in as $name',
                style: TextStyle(color: t.muted, fontSize: 14),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CheckRow extends StatelessWidget {
  const _CheckRow({required this.boxKey, required this.label, required this.value, required this.onChanged});

  final Key boxKey;
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: () => onChanged(!value),
    child: Row(
      children: [
        Checkbox(key: boxKey, value: value, onChanged: (value) => onChanged(value ?? false)),
        Expanded(child: Text(label, style: const TextStyle(fontSize: 14))),
      ],
    ),
  );
}
