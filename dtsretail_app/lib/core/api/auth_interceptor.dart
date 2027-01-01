import 'package:dio/dio.dart';
import '../storage/secure_token_storage.dart';
import '../../features/authentication/domain/entities/auth_session.dart';
import 'api_exception.dart';

/// Adds the access token to every request, and renews it once when the server
/// answers 401.
///
/// The user is signed out only when the server refuses the refresh token, or
/// refuses a request made with a token it has just issued. A lost connection or
/// a server error during renewal keeps the session, so the user can try again.
class AuthInterceptor extends Interceptor {
  AuthInterceptor(this._dio, this._storage, this._refresh, this._onRefreshFailed);

  static const _refreshHeader = 'X-Refresh-Token';

  /// A 401 from these means wrong credentials, not an expired access token.
  static const _credentialPaths = {
    '/auth/login',
    '/auth/refresh',
    '/auth/login/totp',
    '/auth/reset-password',
    '/auth/reset-password/email-code',
    '/auth/reset-password/email-code/verify',
    '/auth/forgot-password',
    '/auth/forgot-password/verify',
    '/auth/reset-password-link',
  };

  final Dio _dio;
  final SecureTokenStorage _storage;
  final Future<AuthSession?> Function(String refreshToken) _refresh;
  final void Function() _onRefreshFailed;

  /// The renewal in progress, shared by every request that fails meanwhile.
  Future<AuthSession?>? _renewal;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) async {
    final session = await _storage.readSession();
    if (session != null) {
      options.headers['Authorization'] = 'Bearer ${session.accessToken}';
    }
    handler.next(options);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    final request = err.requestOptions;
    if (err.response?.statusCode != 401 || _credentialPaths.contains(request.path)) {
      handler.next(err);
      return;
    }

    try {
      if (request.extra['retried'] == true) {
        await _signOut();
        handler.next(err);
        return;
      }

      final session = await _validSession(request);
      if (session == null) {
        await _signOut();
        handler.next(err);
        return;
      }
      handler.resolve(await _retry(request, session));
    } on DioException catch (retryError) {
      handler.next(retryError);
    } on UnauthorizedException {
      await _signOut();
      handler.next(err);
    } on NetworkException catch (e) {
      handler.next(DioException.connectionError(requestOptions: request, reason: e.message));
    } catch (e) {
      // Not a refusal, so the session is kept. Must not surface as the original
      // 401, which tells the user that the session has expired.
      handler.next(
        DioException.badResponse(
          statusCode: 503,
          requestOptions: request,
          response: Response(requestOptions: request, statusCode: 503, statusMessage: 'Token renewal failed: $e'),
        ),
      );
    }
  }

  /// The session to retry [failed] with, renewed unless another request already
  /// did so after [failed] was sent. Null when there is no session.
  Future<AuthSession?> _validSession(RequestOptions failed) async {
    final running = _renewal;
    if (running != null) return running;

    final stored = await _storage.readSession();
    if (stored == null) return null;
    if (failed.headers['Authorization'] != 'Bearer ${stored.accessToken}') return stored;

    // Another request may have started a renewal during the read above.
    return _renewal ??= _renew(stored).whenComplete(() => _renewal = null);
  }

  Future<AuthSession?> _renew(AuthSession old) async {
    final renewed = await _refresh(old.refreshToken);
    // The user may have signed out or switched company in the meantime.
    final current = await _storage.readSession();
    if (current?.refreshToken != old.refreshToken) return current;
    if (renewed != null) await _storage.saveSession(renewed);
    return renewed;
  }

  Future<Response<dynamic>> _retry(RequestOptions request, AuthSession session) {
    request.extra['retried'] = true;
    request.headers['Authorization'] = 'Bearer ${session.accessToken}';
    // Renewal replaces the refresh token that this request was sent with.
    if (request.headers.containsKey(_refreshHeader)) {
      request.headers[_refreshHeader] = session.refreshToken;
    }
    // A form body can be sent only once.
    final body = request.data;
    if (body is FormData) request.data = body.clone();
    return _dio.fetch(request);
  }

  Future<void> _signOut() async {
    await _storage.clear();
    _onRefreshFailed();
  }
}
