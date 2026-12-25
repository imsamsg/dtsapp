import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';

enum BiometricResult { confirmed, notConfirmed, lockedOut }

/// Checks that the person holding the phone is one of its owners.
abstract interface class BiometricAuthenticator {
  /// Whether the phone has a fingerprint or face set up.
  Future<bool> isAvailable();

  Future<BiometricResult> confirm(String reason);
}

class LocalBiometricAuthenticator implements BiometricAuthenticator {
  LocalBiometricAuthenticator(this._auth);

  final LocalAuthentication _auth;

  @override
  Future<bool> isAvailable() async {
    try {
      return (await _auth.getAvailableBiometrics()).isNotEmpty;
    } catch (_) {
      // No biometric support on this platform.
      return false;
    }
  }

  @override
  Future<BiometricResult> confirm(String reason) async {
    try {
      // Not the phone's PIN: it is often shared on store devices.
      final confirmed = await _auth.authenticate(localizedReason: reason, biometricOnly: true);
      return confirmed ? BiometricResult.confirmed : BiometricResult.notConfirmed;
    } on LocalAuthException catch (e) {
      return switch (e.code) {
        LocalAuthExceptionCode.temporaryLockout ||
        LocalAuthExceptionCode.biometricLockout => BiometricResult.lockedOut,
        _ => BiometricResult.notConfirmed,
      };
    }
  }
}

final biometricAuthenticatorProvider = Provider<BiometricAuthenticator>(
  (ref) => LocalBiometricAuthenticator(LocalAuthentication()),
);
