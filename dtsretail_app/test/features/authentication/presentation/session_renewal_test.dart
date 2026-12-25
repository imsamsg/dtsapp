import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dtsretail_app/core/api/dio_client.dart';
import 'package:dtsretail_app/core/storage/secure_token_storage.dart';
import 'package:dtsretail_app/features/authentication/domain/entities/auth_session.dart';
import 'package:dtsretail_app/features/authentication/presentation/providers/auth_providers.dart';

/// A server whose access tokens have all expired except the one it issues on
/// refresh, "new".
class _Server implements HttpClientAdapter {
  _Server({this.status = 200, this.refreshStatus = 200, this.refreshOffline = false, this.acceptNew = true});

  final int status;
  final int refreshStatus;
  final bool refreshOffline;
  final bool acceptNew;
  int refreshes = 0;
  final revoked = <Object?>[];
  final uploads = <int>[];

  @override
  void close({bool force = false}) {}

  ResponseBody _json(int status, Object body) => ResponseBody.fromString(
    jsonEncode(body),
    status,
    headers: {
      Headers.contentTypeHeader: ['application/json'],
    },
  );

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? body, Future<void>? cancel) async {
    final bytes = body == null ? 0 : await body.fold<int>(0, (sum, chunk) => sum + chunk.length);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    if (options.path == '/auth/refresh') {
      refreshes++;
      await Future<void>.delayed(const Duration(milliseconds: 20));
      if (refreshOffline) throw DioException.connectionError(requestOptions: options, reason: 'offline');
      if (refreshStatus != 200) return _json(refreshStatus, {});
      return _json(200, {
        'loginId': 'SAM',
        'firstName': 'Sam',
        'lastName': 'Tan',
        'fullName': 'Sam Tan',
        'companyId': 'BAS',
        'branchId': 'BAS1',
        'roleName': 'STAFF',
        'features': <String>[],
        'accessToken': 'new',
        'refreshToken': 'refresh-new',
        'tokenType': 'Bearer',
        'expiresIn': 600,
      });
    }
    if (!acceptNew || options.headers['Authorization'] != 'Bearer new') return _json(401, {});
    if (options.path == '/auth/revoke') revoked.add(options.headers['X-Refresh-Token']);
    if (options.data is FormData) uploads.add(bytes);
    return _json(status, {});
  }
}

Future<ProviderContainer> _signedInWithExpiredToken(_Server server) async {
  FlutterSecureStorage.setMockInitialValues({});
  final container = ProviderContainer();
  addTearDown(container.dispose);
  await container.read(secureTokenStorageProvider).saveSession(
    AuthSession(
      loginId: 'SAM',
      firstName: 'Sam',
      lastName: 'Tan',
      fullName: 'Sam Tan',
      companyId: 'BAS',
      branchId: 'BAS1',
      roleName: 'STAFF',
      features: const [],
      accessToken: 'old',
      refreshToken: 'refresh-old',
      accessTokenExpiresAt: DateTime(2020),
    ),
  );
  container.read(dioClientProvider).httpClientAdapter = server;
  await container.read(authStateProvider.notifier).restoreSession();
  expect(container.read(authStateProvider), isA<AuthAuthenticated>());
  return container;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<DioException> failure(Future<Object?> request) async {
    try {
      await request;
    } on DioException catch (e) {
      return e;
    }
    fail('Expected the request to fail');
  }

  Future<String?> storedToken(ProviderContainer c) async =>
      (await c.read(secureTokenStorageProvider).readSession())?.accessToken;

  test('requests that expire together share one renewal and all succeed', () async {
    final server = _Server();
    final container = await _signedInWithExpiredToken(server);
    final dio = container.read(dioClientProvider);

    final responses = await Future.wait([for (var i = 0; i < 5; i++) dio.get<Object?>('/figures/$i')]);

    expect(responses.map((r) => r.statusCode), everyElement(200));
    expect(server.refreshes, 1);
    expect(container.read(authStateProvider), isA<AuthAuthenticated>());
  });

  test('an error on the retried request is reported and keeps the session', () async {
    final container = await _signedInWithExpiredToken(_Server(status: 409));

    final error = await failure(container.read(dioClientProvider).post('/receives'));

    expect(error.response?.statusCode, 409);
    expect(container.read(authStateProvider), isA<AuthAuthenticated>());
    expect(await storedToken(container), 'new');
  });

  test('losing the connection during renewal keeps the session', () async {
    final container = await _signedInWithExpiredToken(_Server(refreshOffline: true));

    final error = await failure(container.read(dioClientProvider).get('/figures'));

    expect(error.type, DioExceptionType.connectionError);
    expect(container.read(authStateProvider), isA<AuthAuthenticated>());
    expect(await storedToken(container), 'old');
  });

  test('a server error during renewal keeps the session', () async {
    final container = await _signedInWithExpiredToken(_Server(refreshStatus: 500));

    final error = await failure(container.read(dioClientProvider).get('/figures'));

    expect(error.response?.statusCode, 503);
    expect(container.read(authStateProvider), isA<AuthAuthenticated>());
    expect(await storedToken(container), 'old');
  });

  test('a refused refresh token signs the user out', () async {
    final container = await _signedInWithExpiredToken(_Server(refreshStatus: 401));

    await failure(container.read(dioClientProvider).get('/figures'));

    expect(container.read(authStateProvider), isA<AuthUnauthenticated>());
    expect(await storedToken(container), isNull);
  });

  test('a refused new access token signs the user out without renewing again', () async {
    final server = _Server(acceptNew: false);
    final container = await _signedInWithExpiredToken(server);

    await failure(container.read(dioClientProvider).get('/figures'));

    expect(server.refreshes, 1);
    expect(container.read(authStateProvider), isA<AuthUnauthenticated>());
  });

  test('a photo upload is sent again in full after renewal', () async {
    final server = _Server();
    final container = await _signedInWithExpiredToken(server);

    final response = await container.read(dioClientProvider).post<Object?>(
      '/scan-document',
      data: FormData.fromMap({'file': MultipartFile.fromBytes(List.filled(1000, 7), filename: 'photo.jpg')}),
    );

    expect(response.statusCode, 200);
    expect(server.uploads.single, greaterThan(1000));
  });

  test('signing out during a renewal does not bring the session back', () async {
    final container = await _signedInWithExpiredToken(_Server());

    final request = failure(container.read(dioClientProvider).get('/figures'));
    await Future<void>.delayed(const Duration(milliseconds: 15));
    await container.read(secureTokenStorageProvider).clear();
    await request;

    expect(await storedToken(container), isNull);
  });

  test('signing out revokes the current refresh token', () async {
    final server = _Server();
    final container = await _signedInWithExpiredToken(server);
    await container.read(dioClientProvider).get<Object?>('/figures');

    await container.read(authStateProvider.notifier).logout();

    expect(server.revoked, ['refresh-new']);
  });

  test('signing out with an expired access token revokes the renewed refresh token', () async {
    final server = _Server();
    final container = await _signedInWithExpiredToken(server);

    await container.read(authStateProvider.notifier).logout();

    expect(server.revoked, ['refresh-new']);
    expect(container.read(authStateProvider), isA<AuthUnauthenticated>());
    expect(await storedToken(container), isNull);
  });
}
