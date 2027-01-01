/// A successful credential check may still require another step. These
/// short-lived tokens stay in memory and are never saved as sessions.
sealed class LoginChallenge implements Exception {
  const LoginChallenge(this.loginId, this.token);
  final String loginId;
  final String token;
}

final class PasswordResetChallenge extends LoginChallenge {
  const PasswordResetChallenge(super.loginId, super.token);
}

final class AuthenticatorChallenge extends LoginChallenge {
  const AuthenticatorChallenge(super.loginId, super.token);
}
