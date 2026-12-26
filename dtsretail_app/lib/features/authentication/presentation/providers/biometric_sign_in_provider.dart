import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/api/api_exception.dart';
import '../../../../core/services/biometric_authenticator.dart';
import '../../../../core/storage/saved_credentials_storage.dart';
import '../../../../core/storage/secure_token_storage.dart';
import 'auth_providers.dart';

class BiometricSignInState {
  const BiometricSignInState({this.kind, this.username});

  /// What the phone has set up, or null when it has nothing.
  final BiometricKind? kind;

  /// Who is signed in this way, or null when it is off.
  final String? username;

  bool get isAvailable => kind != null;
  bool get isOn => isAvailable && username != null;
}

class BiometricSignInNotifier extends StateNotifier<BiometricSignInState> {
  BiometricSignInNotifier(this._ref) : super(const BiometricSignInState()) {
    _load();
  }

  final Ref _ref;

  static const lockedOutMessage = 'Too many attempts. Unlock your phone with its PIN or passcode, or use your password.';

  BiometricAuthenticator get _authenticator => _ref.read(biometricAuthenticatorProvider);
  SavedCredentialsStorage get _storage => _ref.read(savedCredentialsStorageProvider);

  Future<void> _load() async {
    final kind = await _authenticator.available();
    final saved = kind == null ? null : await _readSaved();
    if (mounted) state = BiometricSignInState(kind: kind, username: saved?.username);
  }

  Future<SavedCredentials?> _readSaved() async {
    try {
      return await _storage.read();
    } catch (_) {
      // Unreadable, for example after the phone's keys were reset.
      return null;
    }
  }

  Future<BiometricResult> confirmOwner() => _authenticator.confirm('Turn on faster sign-in to DTS Retail');

  /// Call only after the server has accepted these details.
  Future<void> turnOn({required String username, required String password}) async {
    await _storage.save((username: username, password: password));
    state = BiometricSignInState(kind: state.kind, username: username);
  }

  /// Turns it on for the signed-in user once the server accepts [password].
  /// Returns a message to show, or null when it is on.
  Future<String?> turnOnWithPassword(String password) async {
    final session = await _ref.read(secureTokenStorageProvider).readSession();
    if (session == null) return 'You are signed out. Sign in again.';
    try {
      await _ref.read(authRepositoryProvider).checkPassword(password, session);
    } on UnauthorizedException {
      return 'That password is not right.';
    } on ApiException catch (e) {
      return e.message;
    }
    final result = await confirmOwner();
    if (result == BiometricResult.lockedOut) return lockedOutMessage;
    if (result != BiometricResult.confirmed) return '${state.kind?.title} not confirmed. Try again.';
    await turnOn(username: session.loginId, password: password);
    return null;
  }

  Future<void> turnOff() async {
    await _storage.clear();
    state = BiometricSignInState(kind: state.kind);
  }

  /// Signs in with the saved details once the phone's owner is confirmed.
  /// Returns a message to show, or null when signed in or cancelled.
  Future<String?> signIn() async {
    final result = await _authenticator.confirm('Sign in to DTS Retail as ${state.username}');
    if (result == BiometricResult.lockedOut) return lockedOutMessage;
    if (result != BiometricResult.confirmed) return null;

    final saved = await _readSaved();
    if (saved != null) {
      await _ref.read(authStateProvider.notifier).login(username: saved.username, password: saved.password);
      final auth = _ref.read(authStateProvider);
      if (auth is! AuthUnauthenticated) return null;
      if (!auth.credentialsRefused) return auth.errorMessage;
    }
    // Refused or unreadable: trying again could lock the account.
    await turnOff();
    return 'Your saved sign-in no longer works. Sign in with your password.';
  }
}

final biometricSignInProvider = StateNotifierProvider<BiometricSignInNotifier, BiometricSignInState>(
  BiometricSignInNotifier.new,
);
