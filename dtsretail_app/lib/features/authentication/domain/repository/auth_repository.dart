import '../../../../core/api/api_exception.dart';
import '../entities/auth_session.dart';
import '../entities/company_option.dart';

abstract interface class AuthRepository {
  Future<AuthSession> login({required String username, required String password, String? companyId});
  /// Throws [UnauthorizedException] when [password] is not the one of [session]'s user.
  Future<void> checkPassword(String password, AuthSession session);
  Future<AuthSession> refresh(String refreshToken);
  Future<void> logout(String refreshToken);
  Future<List<CompanyOption>> companies();
  Future<AuthSession> switchCompany(String companyId, String refreshToken);
}
