import '../datasource/remote/auth_remote_datasource.dart';
import '../mappers/auth_session_mapper.dart';
import '../models/login_request_dto.dart';
import '../../domain/entities/auth_session.dart';
import '../../domain/entities/company_option.dart';
import '../../domain/repository/auth_repository.dart';

class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl(this._remote);

  final AuthRemoteDatasource _remote;

  @override
  Future<AuthSession> login({required String username, required String password, String? companyId}) async {
    final dto = await _remote.login(LoginRequestDto(username: username, password: password, companyId: companyId));
    return dto.toDomain();
  }

  @override
  Future<void> checkPassword(String password, AuthSession session) async {
    final unused = await _remote.checkPassword(
      LoginRequestDto(username: session.loginId, password: password, companyId: session.companyId),
      accessToken: session.accessToken,
    );
    if (unused == null) return;
    try {
      await _remote.revoke(unused);
    } catch (_) {
      // The password was accepted; the spare token expires by itself.
    }
  }

  @override
  Future<AuthSession> refresh(String refreshToken) async {
    final dto = await _remote.refresh(refreshToken);
    return dto.toDomain();
  }

  @override
  Future<void> logout(String refreshToken) => _remote.revoke(refreshToken);

  @override
  Future<List<CompanyOption>> companies() => _remote.companies();

  @override
  Future<AuthSession> switchCompany(String companyId, String refreshToken) async {
    final dto = await _remote.switchCompany(companyId, refreshToken);
    return dto.toDomain();
  }
}
