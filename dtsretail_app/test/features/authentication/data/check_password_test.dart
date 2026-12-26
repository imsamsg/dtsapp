import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dtsretail_app/core/api/api_exception.dart';
import 'package:dtsretail_app/features/authentication/data/datasource/remote/auth_remote_datasource.dart';
import 'package:dtsretail_app/features/authentication/data/repository/auth_repository_impl.dart';
import 'package:dtsretail_app/features/authentication/domain/entities/auth_session.dart';

class _FakeServer implements HttpClientAdapter {
  _FakeServer(this.status, this.loginBody);
  final int status;
  final Map<String, Object?> loginBody;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? body, Future<void>? cancel) async {
    requests.add(options);
    final login = options.path == '/auth/login';
    return ResponseBody.fromString(
      jsonEncode(login ? loginBody : {'success': true}),
      login ? status : 200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  final session = AuthSession(
    loginId: 'DEMO',
    firstName: 'Demo',
    lastName: 'User',
    fullName: 'Demo User',
    companyId: 'BAS',
    branchId: 'BAS1',
    roleName: 'STAFF',
    features: const [],
    accessToken: 'x.${base64Url.encode(utf8.encode(jsonEncode({'sid': 42}))).replaceAll('=', '')}.x',
    refreshToken: 'current',
    accessTokenExpiresAt: DateTime(2030),
  );

  Future<List<RequestOptions>> check(_FakeServer server) async {
    final dio = Dio()..httpClientAdapter = server;
    await AuthRepositoryImpl(AuthRemoteDatasource(dio)).checkPassword('pass', session);
    return server.requests;
  }

  test('checks within the current login session and gives back only the spare token', () async {
    final requests = await check(_FakeServer(200, {'refreshToken': 'spare'}));
    expect(requests.first.data, {'username': 'DEMO', 'password': 'pass', 'companyId': 'BAS', 'resumeSessionId': 42});
    expect(requests.last.path, '/auth/revoke');
    expect(requests.last.headers['X-Refresh-Token'], 'spare');
  });

  test('accepts the password when the server goes on to ask for a code', () async {
    expect(await check(_FakeServer(200, {'totpRequired': true})), hasLength(1));
  });

  test('reports a wrong password', () {
    expect(check(_FakeServer(401, {'message': 'Invalid credentials'})), throwsA(isA<UnauthorizedException>()));
  });
}
