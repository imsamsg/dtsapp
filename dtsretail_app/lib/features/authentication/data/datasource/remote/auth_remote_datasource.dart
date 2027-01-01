import 'dart:convert';
import '../../../../../core/api/api_exception.dart';
import '../../../domain/entities/login_challenge.dart';
import 'package:dio/dio.dart';
import '../../../../../core/api/api_call_guard.dart';
import '../../models/login_request_dto.dart';
import '../../models/login_response_dto.dart';
import '../../../domain/entities/company_option.dart';

class AuthRemoteDatasource {
  AuthRemoteDatasource(this._dio);

  final Dio _dio;

  Future<LoginResponseDto> login(LoginRequestDto request) {
    return guardApiCall(() async {
      final response = await _dio.post('/auth/login', data: request.toJson());
      return _loginResult(response.data);
    });
  }

  LoginResponseDto _loginResult(dynamic data) {
    if (data is! Map<String, dynamic>) throw const ServerException('Invalid sign-in response.');
    final id = data['loginId'];
    if (id is! String || id.trim().isEmpty) throw const ServerException('Missing account.');
    if (data['passwordResetRequired'] == true || data['totpRequired'] == true) {
      final reset = data['passwordResetRequired'] == true;
      final token = data[reset ? 'passwordResetToken' : 'totpToken'];
      if (token is! String || token.isEmpty) throw const ServerException('Missing sign-in challenge.');
      if (reset) throw PasswordResetChallenge(id, token);
      throw AuthenticatorChallenge(id, token);
    }
    if (data['accessToken'] == null || data['refreshToken'] == null) {
      throw const ServerException('Sign-in did not complete.');
    }
    return LoginResponseDto.fromJson(data);
  }

  Future<DateTime> resetEmailCode(String token, String email, {String? code}) => guardApiCall(() async {
    final response = await _dio.post(
      code == null ? '/auth/reset-password/email-code' : '/auth/reset-password/email-code/verify',
      data: {'resetToken': token, 'email': email, if (code != null) 'emailCode': code},
    );
    final expiry = response.data?['expiresAt'];
    if (expiry is! int) throw const ServerException('Missing code expiry. Request another code.');
    return DateTime.fromMillisecondsSinceEpoch(expiry);
  });

  Future<LoginResponseDto> completeReset(
    PasswordResetChallenge challenge,
    String email,
    String code,
    String password,
  ) => guardApiCall(() async {
    final response = await _dio.post(
      '/auth/reset-password',
      data: {
        'resetToken': challenge.token,
        'email': email,
        'emailCode': code,
        'newPassword': password,
        'confirmPassword': password,
      },
    );
    return _loginResult(response.data);
  });

  Future<LoginResponseDto> completeTotp(AuthenticatorChallenge challenge, String code) => guardApiCall(() async {
    final response = await _dio.post('/auth/login/totp', data: {'totpToken': challenge.token, 'code': code});
    return _loginResult(response.data);
  });

  Future<void> sendRecoveryCode(String username) => guardApiCall(() async {
    final response = await _dio.post('/auth/forgot-password', data: {'username': username});
    switch (response.data?['status']) {
      case 'SENT':
        return;
      case 'FORCED_RESET':
        throw const ApiValidationException('Sign in with your current password or POS PIN to verify your email.');
      case 'NO_EMAIL':
        throw const ApiValidationException('No verified email is on file. Contact your administrator.');
      default:
        throw const ServerException('Could not send a code. Try again.');
    }
  });

  Future<({String token, bool needsTotp})> verifyRecoveryCode(String username, String code) => guardApiCall(() async {
    final response = await _dio.post('/auth/forgot-password/verify', data: {'username': username, 'code': code});
    final token = response.data?['resetToken'];
    if (token is! String || token.isEmpty) throw const ServerException('Could not verify the code.');
    return (token: token, needsTotp: response.data['totpRequired'].toString() == 'true');
  });

  Future<void> recoverPassword(String token, String password, String? totp) => guardApiCall(() async {
    await _dio.post(
      '/auth/reset-password-link',
      data: {
        'resetToken': token,
        'newPassword': password,
        'confirmPassword': password,
        if (totp != null) 'totpCode': totp,
      },
    );
  });

  /// Signs in again within the login session of [accessToken]. Returns the
  /// refresh token this issued, or null when the server wants a further step
  /// such as an authenticator code, which it asks only after a right password.
  Future<String?> checkPassword(LoginRequestDto request, {required String accessToken}) {
    return guardApiCall(() async {
      final response = await _dio.post(
        '/auth/login',
        data: {...request.toJson(), 'resumeSessionId': _sessionId(accessToken)},
      );
      if (response.data['passwordResetRequired'] == true) {
        throw const ApiValidationException('Sign in again to reset your password.');
      }
      return (response.data as Map<String, dynamic>)['refreshToken'] as String?;
    });
  }

  /// The login session named in the token, so the server does not start another.
  static Object? _sessionId(String accessToken) {
    try {
      final payload = utf8.decode(base64Url.decode(base64Url.normalize(accessToken.split('.')[1])));
      return (jsonDecode(payload) as Map<String, dynamic>)['sid'];
    } catch (_) {
      return null;
    }
  }

  Future<LoginResponseDto> refresh(String refreshToken) {
    return guardApiCall(() async {
      final response = await _dio.post('/auth/refresh', options: Options(headers: {'X-Refresh-Token': refreshToken}));
      return LoginResponseDto.fromJson(response.data as Map<String, dynamic>);
    });
  }

  Future<void> revoke(String refreshToken) {
    return guardApiCall(() async {
      await _dio.post('/auth/revoke', options: Options(headers: {'X-Refresh-Token': refreshToken}));
    });
  }

  Future<List<CompanyOption>> companies() {
    return guardApiCall(() async {
      final response = await _dio.get('/auth/companies');
      return (response.data as List).cast<Map<String, dynamic>>().map(CompanyOption.fromJson).toList();
    });
  }

  /// Issues tokens for another company and revokes [refreshToken].
  Future<LoginResponseDto> switchCompany(String companyId, String refreshToken) {
    return guardApiCall(() async {
      final response = await _dio.post(
        '/auth/switch-company',
        data: {'companyId': companyId},
        options: Options(headers: {'X-Refresh-Token': refreshToken}),
      );
      return LoginResponseDto.fromJson(response.data as Map<String, dynamic>);
    });
  }
}
