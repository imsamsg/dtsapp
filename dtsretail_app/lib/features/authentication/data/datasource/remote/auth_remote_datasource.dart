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
