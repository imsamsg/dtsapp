import 'dart:convert';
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
      return LoginResponseDto.fromJson(response.data as Map<String, dynamic>);
    });
  }

  /// Signs in again within the login session of [accessToken]. Returns the
  /// refresh token this issued, or null when the server wants a further step
  /// such as an authenticator code, which it asks only after a right password.
  Future<String?> checkPassword(LoginRequestDto request, {required String accessToken}) {
    return guardApiCall(() async {
      final response = await _dio.post(
        '/auth/login',
        data: {...request.toJson(), 'resumeSessionId': _sessionId(accessToken)},
      );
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
      final response = await _dio.post(
        '/auth/refresh',
        options: Options(headers: {'X-Refresh-Token': refreshToken}),
      );
      return LoginResponseDto.fromJson(response.data as Map<String, dynamic>);
    });
  }

  Future<void> revoke(String refreshToken) {
    return guardApiCall(() async {
      await _dio.post(
        '/auth/revoke',
        options: Options(headers: {'X-Refresh-Token': refreshToken}),
      );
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
