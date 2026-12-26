import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/storage/remembered_username_storage.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../../../shared/widgets/panel_columns.dart';
import '../../../../core/services/biometric_authenticator.dart';
import '../providers/auth_providers.dart';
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

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final authState = ref.watch(authStateProvider);
    final isLoading = authState is AuthLoading;
    final errorMessage = _biometricMessage ??
        (authState is AuthUnauthenticated ? authState.errorMessage : null);
    final biometrics = ref.watch(biometricSignInProvider);

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(28, 24, 28, 24),
          child: Form(
            key: _formKey,
            child: AutofillGroup(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 960),
                  child: PanelColumns(
                    gap: 24,
                    left: const [_Brand(), _HeroCard()],
                    right: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Welcome back',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            biometrics.isOn
                                ? 'Continue as ${biometrics.username}.'
                                : 'Sign in with your warehouse account.',
                            style: TextStyle(color: t.muted, fontSize: 14),
                          ),
                          const SizedBox(height: 20),
                          if (errorMessage != null) ...[
                            BannerCard(
                              tone: AppTone.danger,
                              icon: Icons.error_outline_rounded,
                              title: errorMessage,
                            ),
                            const SizedBox(height: 16),
                          ],
                          if (biometrics.isOn) ...[
                            FilledButton(
                              key: const Key('biometric_login_button'),
                              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(60)),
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
                            const SizedBox(height: 20),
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
                            const SizedBox(height: 20),
                          ],
                          TextFormField(
                            key: const Key('username_field'),
                            controller: _usernameController,
                            autofillHints: const [AutofillHints.username],
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: 'Username',
                              suffixIcon: Icon(Icons.person_outline_rounded),
                            ),
                            validator: (value) => (value == null || value.isEmpty)
                                ? 'Username is required'
                                : null,
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            key: const Key('password_field'),
                            controller: _passwordController,
                            obscureText: _obscurePassword,
                            autofillHints: const [AutofillHints.password],
                            decoration: InputDecoration(
                              labelText: 'Password',
                              suffixIcon: IconButton(
                                key: const Key('password_visibility_toggle'),
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                ),
                                tooltip: _obscurePassword
                                    ? 'Show password'
                                    : 'Hide password',
                                onPressed: () => setState(
                                  () => _obscurePassword = !_obscurePassword,
                                ),
                              ),
                            ),
                            validator: (value) => (value == null || value.isEmpty)
                                ? 'Password is required'
                                : null,
                          ),
                          const SizedBox(height: 10),
                          InkWell(
                            onTap: () => setState(() => _rememberMe = !_rememberMe),
                            child: Row(
                              children: [
                                Checkbox(
                                  key: const Key('remember_me_checkbox'),
                                  value: _rememberMe,
                                  onChanged: (value) =>
                                      setState(() => _rememberMe = value ?? false),
                                ),
                                const Text(
                                  'Remember username',
                                  style: TextStyle(fontSize: 14),
                                ),
                              ],
                            ),
                          ),
                          if (biometrics.isAvailable && !biometrics.isOn)
                            InkWell(
                              onTap: () =>
                                  setState(() => _useBiometrics = !_useBiometrics),
                              child: Row(
                                children: [
                                  Checkbox(
                                    key: const Key('biometric_checkbox'),
                                    value: _useBiometrics,
                                    onChanged: (value) => setState(
                                      () => _useBiometrics = value ?? false,
                                    ),
                                  ),
                                  Expanded(
                                    child: Text(
                                      'Use ${biometrics.kind!.label} next time',
                                      style: const TextStyle(fontSize: 14),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          const SizedBox(height: 14),
                          FilledButton(
                            key: const Key('login_button'),
                            // Second choice while the button above is offered.
                            style: biometrics.isOn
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
                                          color: biometrics.isOn ? t.primary : Colors.white,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      const Text('Signing In...'),
                                    ],
                                  )
                                : const Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(Icons.arrow_forward_rounded, size: 18),
                                      SizedBox(width: 8),
                                      Text('Sign in'),
                                    ],
                                  ),
                          ),
                          const SizedBox(height: 18),
                          Center(
                            child: Text(
                              'Need access? Contact your administrator',
                              style: TextStyle(
                                color: t.primary,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          Divider(color: t.border),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Icon(Icons.verified_user_outlined, size: 18, color: t.muted),
                              const SizedBox(width: 8),
                              Text(
                                'Secure workspace',
                                style: TextStyle(color: t.muted, fontSize: 12),
                              ),
                            ],
                          ),
                        ],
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

  Future<void> _signInWithBiometrics() async {
    FocusScope.of(context).unfocus();
    setState(() => _biometricMessage = null);
    final message = await ref.read(biometricSignInProvider.notifier).signIn();
    if (mounted && message != null) setState(() => _biometricMessage = message);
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

    final username = _usernameController.text.trim();
    final password = _passwordController.text;
    final useBiometrics = _useBiometrics;
    await ref
        .read(authStateProvider.notifier)
        .login(username: username, password: password);

    if (!mounted) return;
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
            fontSize: 24,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard();

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: t.tint,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(Icons.warehouse_outlined, size: 44, color: t.primary),
              Text(
                'YOUR SHIFT, CONNECTED',
                style: TextStyle(
                  color: t.primary,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            'Good work starts here.',
            style: TextStyle(
              color: t.primary,
              fontSize: 30,
              height: 1.25,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Stock, picks and shifts.\nOne clear view of your warehouse.',
            style: TextStyle(color: t.primary, fontSize: 14, height: 1.5),
          ),
        ],
      ),
    );
  }
}
