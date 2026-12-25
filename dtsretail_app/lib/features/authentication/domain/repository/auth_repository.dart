import '../entities/auth_session.dart';
import '../entities/company_option.dart';

abstract interface class AuthRepository {
  Future<AuthSession> login({required String username, required String password, String? companyId});
  Future<AuthSession> refresh(String refreshToken);
  Future<void> logout(String refreshToken);
  Future<List<CompanyOption>> companies();
  Future<AuthSession> switchCompany(String companyId, String refreshToken);
}
