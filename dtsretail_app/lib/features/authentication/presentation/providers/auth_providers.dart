import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/api/api_exception.dart';
import '../../../../core/api/auth_interceptor.dart';
import '../../../../core/api/dio_client.dart';
import '../../../../core/storage/secure_token_storage.dart';
import '../../../notifications/presentation/providers/push_registration.dart';
import '../../data/datasource/remote/auth_remote_datasource.dart';
import '../../data/repository/auth_repository_impl.dart';
import '../../domain/entities/auth_session.dart';
import '../../domain/entities/login_challenge.dart';
import '../../data/mappers/auth_session_mapper.dart';
import '../../domain/entities/company_option.dart';
import '../../domain/repository/auth_repository.dart';
import '../../domain/usecases/login_usecase.dart';
import '../../domain/usecases/logout_usecase.dart';
import '../../domain/usecases/refresh_token_usecase.dart';

sealed class AuthState {
  const AuthState();
}

class AuthLoading extends AuthState {
  const AuthLoading();
}

class AuthUnauthenticated extends AuthState {
  const AuthUnauthenticated({this.errorMessage, this.credentialsRefused = false});
  final String? errorMessage;

  /// The server refused the username or password, as opposed to being unreachable.
  final bool credentialsRefused;
}

class AuthChallenged extends AuthState {
  const AuthChallenged(this.challenge);
  final LoginChallenge challenge;
}

class AuthAuthenticated extends AuthState {
  const AuthAuthenticated(this.session);
  final AuthSession session;
}

final authRemoteDatasourceProvider = Provider<AuthRemoteDatasource>((ref) {
  return AuthRemoteDatasource(ref.watch(dioClientProvider));
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepositoryImpl(ref.watch(authRemoteDatasourceProvider));
});

final loginUsecaseProvider = Provider((ref) => LoginUsecase(ref.watch(authRepositoryProvider)));
final logoutUsecaseProvider = Provider((ref) => LogoutUsecase(ref.watch(authRepositoryProvider)));
final refreshTokenUsecaseProvider = Provider((ref) => RefreshTokenUsecase(ref.watch(authRepositoryProvider)));

class AuthStateNotifier extends StateNotifier<AuthState> {
  AuthStateNotifier(this._ref) : super(const AuthLoading()) {
    _wireInterceptor();
    restoreSession();
  }

  final Ref _ref;

  void _wireInterceptor() {
    final dio = _ref.read(dioClientProvider);
    final storage = _ref.read(secureTokenStorageProvider);
    dio.interceptors.add(
      AuthInterceptor(
        dio,
        storage,
        (refreshToken) => _ref.read(refreshTokenUsecaseProvider)(refreshToken),
        () => state = const AuthUnauthenticated(),
      ),
    );
  }

  /// Never leaves the app waiting: when the saved sign-in cannot be read in
  /// time, the sign-in page opens.
  Future<void> restoreSession() async {
    final storage = _ref.read(secureTokenStorageProvider);
    AuthSession? session;
    try {
      session = await storage.readSession().timeout(restoreTimeout);
    } catch (_) {
      session = null;
    }
    if (state is! AuthLoading) return;
    state = session == null ? const AuthUnauthenticated() : AuthAuthenticated(session);
  }

  static const restoreTimeout = Duration(seconds: 8);

  Future<void> login({required String username, required String password, String? companyId}) async {
    state = const AuthLoading();
    try {
      final session = await _ref.read(loginUsecaseProvider)(
        username: username,
        password: password,
        companyId: companyId,
      );
      await _ref.read(secureTokenStorageProvider).saveSession(session);
      state = AuthAuthenticated(session);
    } on LoginChallenge catch (challenge) {
      state = AuthChallenged(challenge);
    } on ApiException catch (e) {
      final message = e is UnauthorizedException
          ? 'Invalid username or password.'
          : 'Unable to log in. Please try again.';
      state = AuthUnauthenticated(errorMessage: message, credentialsRefused: e is UnauthorizedException);
    }
  }

  void cancelChallenge() {
    if (state is AuthChallenged) state = const AuthUnauthenticated();
  }

  Future<void> finishChallenge(LoginChallenge challenge, String code, {String? email, String? password}) async {
    final pending = state;
    if (pending is! AuthChallenged || pending.challenge != challenge) return;
    final remote = _ref.read(authRemoteDatasourceProvider);
    try {
      final result = switch (challenge) {
        PasswordResetChallenge() => await remote.completeReset(challenge, email!, code, password!),
        AuthenticatorChallenge() => await remote.completeTotp(challenge, code),
      };
      if (state != pending) return;
      final session = result.toDomain();
      await _ref.read(secureTokenStorageProvider).saveSession(session);
      state = AuthAuthenticated(session);
    } on LoginChallenge catch (next) {
      if (state == pending) state = AuthChallenged(next);
    }
  }

  /// Keeps the current state until the new tokens arrive, so a refused switch
  /// leaves the user where they were. Throws [ApiException] on failure.
  Future<void> switchCompany(String companyId) async {
    final storage = _ref.read(secureTokenStorageProvider);
    // Read from storage: a token refresh rotates it without updating state.
    final current = await storage.readSession();
    if (current == null) return;
    final session = await _ref.read(authRepositoryProvider).switchCompany(companyId, current.refreshToken);
    await storage.saveSession(session);
    state = AuthAuthenticated(session);
  }

  Future<void> logout() async {
    // Needs the access token, so it comes before the session is revoked.
    await _ref.read(pushRegistrationProvider).unregister();
    final storage = _ref.read(secureTokenStorageProvider);
    try {
      // Read from storage: a token refresh rotates it without updating state.
      final current = await storage.readSession();
      if (current != null) await _ref.read(logoutUsecaseProvider)(current.refreshToken);
    } catch (_) {
      // Best-effort revoke; clear local session regardless.
    }
    await storage.clear();
    state = const AuthUnauthenticated();
  }
}

/// Companies the user is assigned to. Read again after a switch, which changes
/// the current one.
final companiesProvider = FutureProvider.autoDispose<List<CompanyOption>>((ref) {
  ref.watch(
    authStateProvider.select(
      (auth) => auth is AuthAuthenticated ? (auth.session.loginId, auth.session.companyId) : null,
    ),
  );
  return ref.watch(authRepositoryProvider).companies();
});

/// False until the list arrives and for users with a single company. True when
/// the list fails to load, as the switcher is where it can be retried.
final canSwitchCompanyProvider = Provider.autoDispose<bool>((ref) {
  final companies = ref.watch(companiesProvider);
  return companies.hasError || (companies.valueOrNull?.length ?? 0) > 1;
});

final authStateProvider = StateNotifierProvider<AuthStateNotifier, AuthState>((ref) {
  return AuthStateNotifier(ref);
});
