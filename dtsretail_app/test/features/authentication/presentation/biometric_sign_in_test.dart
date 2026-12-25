import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dtsretail_app/core/api/api_exception.dart';
import 'package:dtsretail_app/core/services/biometric_authenticator.dart';
import 'package:dtsretail_app/core/storage/saved_credentials_storage.dart';
import 'package:dtsretail_app/features/authentication/domain/entities/auth_session.dart';
import 'package:dtsretail_app/features/authentication/domain/entities/company_option.dart';
import 'package:dtsretail_app/features/authentication/domain/repository/auth_repository.dart';
import 'package:dtsretail_app/features/authentication/presentation/pages/login_page.dart';
import 'package:dtsretail_app/features/authentication/presentation/providers/auth_providers.dart';

class _FakeAuthenticator implements BiometricAuthenticator {
  _FakeAuthenticator({this.available = true});
  final bool available;
  BiometricResult result = BiometricResult.confirmed;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<BiometricResult> confirm(String reason) async => result;
}

class _FakeAuthRepository implements AuthRepository {
  Object? error;
  final logins = <(String, String)>[];

  @override
  Future<AuthSession> login({required String username, required String password, String? companyId}) async {
    logins.add((username, password));
    if (error != null) throw error!;
    return AuthSession(
      loginId: username,
      firstName: 'Demo',
      lastName: 'User',
      fullName: 'Demo User',
      companyId: 'BAS',
      branchId: 'BAS1',
      roleName: 'STAFF',
      features: const [],
      accessToken: 'a',
      refreshToken: 'r',
      accessTokenExpiresAt: DateTime.now().add(const Duration(minutes: 10)),
    );
  }

  @override
  Future<AuthSession> refresh(String refreshToken) => throw UnimplementedError();
  @override
  Future<void> logout(String refreshToken) async {}
  @override
  Future<List<CompanyOption>> companies() => throw UnimplementedError();
  @override
  Future<AuthSession> switchCompany(String companyId, String refreshToken) => throw UnimplementedError();
}

const _button = Key('biometric_login_button');
const _checkbox = Key('biometric_checkbox');

void main() {
  late _FakeAuthRepository repository;
  late SavedCredentialsStorage storage;
  late ProviderContainer container;

  Future<void> open(WidgetTester tester, _FakeAuthenticator authenticator, {bool saved = false}) async {
    await tester.binding.setSurfaceSize(const Size(400, 1300));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    storage = SavedCredentialsStorage(const FlutterSecureStorage());
    if (saved) await storage.save((username: 'demo', password: 'pass'));
    repository = _FakeAuthRepository();
    container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(repository),
        biometricAuthenticatorProvider.overrideWithValue(authenticator),
        savedCredentialsStorageProvider.overrideWithValue(storage),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const MaterialApp(home: LoginPage())),
    );
    await tester.pumpAndSettle();
  }

  Future<void> signInWithPassword(WidgetTester tester) async {
    await tester.enterText(find.byKey(const Key('username_field')), 'demo');
    await tester.enterText(find.byKey(const Key('password_field')), 'pass');
    await tester.tap(find.byKey(const Key('login_button')));
    await tester.pumpAndSettle();
  }

  testWidgets('saves the sign-in only when the box is ticked and the password is accepted', (tester) async {
    await open(tester, _FakeAuthenticator());
    await signInWithPassword(tester);
    expect(await storage.read(), isNull);

    repository.error = const UnauthorizedException('refused');
    await tester.tap(find.byKey(_checkbox));
    await signInWithPassword(tester);
    expect(await storage.read(), isNull);

    repository.error = null;
    await signInWithPassword(tester);
    expect(await storage.read(), (username: 'demo', password: 'pass'));
  });

  testWidgets('does not turn on when the owner is not confirmed', (tester) async {
    await open(tester, _FakeAuthenticator()..result = BiometricResult.notConfirmed);
    await tester.tap(find.byKey(_checkbox));
    await signInWithPassword(tester);
    expect(repository.logins, isEmpty);

    await signInWithPassword(tester);
    expect(repository.logins, hasLength(1));
    expect(await storage.read(), isNull);
  });

  testWidgets('signs in with one tap once confirmed', (tester) async {
    await open(tester, _FakeAuthenticator(), saved: true);
    expect(find.byKey(_checkbox), findsNothing);
    await tester.tap(find.byKey(_button));
    await tester.pumpAndSettle();
    expect(repository.logins, [('demo', 'pass')]);
    expect(container.read(authStateProvider), isA<AuthAuthenticated>());
  });

  testWidgets('never sends the saved password when the fingerprint is not confirmed', (tester) async {
    final authenticator = _FakeAuthenticator()..result = BiometricResult.notConfirmed;
    await open(tester, authenticator, saved: true);
    await tester.tap(find.byKey(_button));
    await tester.pumpAndSettle();
    expect(find.textContaining('Too many attempts'), findsNothing);

    authenticator.result = BiometricResult.lockedOut;
    await tester.tap(find.byKey(_button));
    await tester.pumpAndSettle();
    expect(find.textContaining('Too many attempts'), findsOneWidget);
    expect(repository.logins, isEmpty);
  });

  testWidgets('forgets a refused password but keeps it when the server is unreachable', (tester) async {
    await open(tester, _FakeAuthenticator(), saved: true);
    repository.error = const NetworkException('offline');
    await tester.tap(find.byKey(_button));
    await tester.pumpAndSettle();
    expect(await storage.read(), isNotNull);
    expect(find.text('Unable to log in. Please try again.'), findsOneWidget);

    repository.error = const UnauthorizedException('refused');
    await tester.tap(find.byKey(_button));
    await tester.pumpAndSettle();
    expect(await storage.read(), isNull);
    expect(find.byKey(_button), findsNothing);
    expect(find.textContaining('no longer works'), findsOneWidget);
  });

  testWidgets('offers nothing on a phone without a fingerprint or face set up', (tester) async {
    await open(tester, _FakeAuthenticator(available: false), saved: true);
    expect(find.byKey(_button), findsNothing);
    expect(find.byKey(_checkbox), findsNothing);
  });
}
