import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';

enum BiometricResult { confirmed, notConfirmed, lockedOut }

/// What the phone checks. Android does not tell apps which one is set up.
enum BiometricKind {
  faceId('Face ID'),
  touchId('Touch ID'),
  fingerprintOrFace('fingerprint or face');

  const BiometricKind(this.label);
  final String label;

  /// For the start of a sentence.
  String get title => label[0].toUpperCase() + label.substring(1);

  String get signInLabel => this == fingerprintOrFace ? 'Use fingerprint or face' : 'Sign in with $label';
}

/// Checks that the person holding the phone is one of its owners.
abstract interface class BiometricAuthenticator {
  /// Null when the phone has no fingerprint or face set up.
  Future<BiometricKind?> available();

  Future<BiometricResult> confirm(String reason);
}

class LocalBiometricAuthenticator implements BiometricAuthenticator {
  LocalBiometricAuthenticator(this._auth);

  final LocalAuthentication _auth;

  @override
  Future<BiometricKind?> available() async {
    try {
      final types = await _auth.getAvailableBiometrics();
      if (types.isEmpty) return null;
      if (defaultTargetPlatform != TargetPlatform.iOS) return BiometricKind.fingerprintOrFace;
      return types.contains(BiometricType.face) ? BiometricKind.faceId : BiometricKind.touchId;
    } catch (_) {
      // No biometric support on this platform.
      return null;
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
