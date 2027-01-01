import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dtsretail_app/core/api/dio_client.dart';
import 'package:dtsretail_app/core/storage/secure_token_storage.dart';
import 'package:dtsretail_app/features/authentication/domain/entities/login_challenge.dart';
import 'package:dtsretail_app/features/authentication/presentation/pages/reset_password_page.dart';
import 'package:dtsretail_app/features/authentication/presentation/providers/auth_providers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ProviderContainer container;
  late List<RequestOptions> requests;
  late DateTime expiry;
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    container = ProviderContainer();
    addTearDown(container.dispose);
    requests = [];
    expiry = DateTime.now().add(const Duration(minutes: 30));
    container
        .read(dioClientProvider)
        .interceptors
        .add(
          InterceptorsWrapper(
            onRequest: (req, handler) {
              requests.add(req);
              final data = switch (req.path) {
                '/auth/login' => {'loginId': 'SAM', 'passwordResetRequired': true, 'passwordResetToken': 'reset'},
                '/auth/reset-password/email-code' ||
                '/auth/reset-password/email-code/verify' => {'expiresAt': expiry.millisecondsSinceEpoch},
                '/auth/reset-password' => {'loginId': 'SAM', 'totpRequired': true, 'totpToken': 'challenge'},
                '/auth/login/totp' => {
                  'loginId': 'SAM',
                  'firstName': 'Sam',
                  'lastName': 'Tan',
                  'fullName': 'Sam Tan',
                  'companyId': 'HQ',
                  'branchId': 'HQ',
                  'roleName': 'STAFF',
                  'features': <String>[],
                  'accessToken': 'access',
                  'refreshToken': 'refresh',
                  'tokenType': 'Bearer',
                  'expiresIn': 600,
                },
                '/auth/forgot-password' => {'status': 'SENT'},
                '/auth/forgot-password/verify' => {'resetToken': 'recovery', 'totpRequired': 'true'},
                '/auth/reset-password-link' => <String, dynamic>{},
                _ => throw StateError(req.path),
              };
              handler.resolve(Response(requestOptions: req, data: data, statusCode: 200));
            },
          ),
        );
  });

  test('sign-in saves no session until reset and second factor both succeed', () async {
    final auth = container.read(authStateProvider.notifier);
    await auth.restoreSession();
    await auth.login(username: 'SAM', password: 'sample');
    final reset = (container.read(authStateProvider) as AuthChallenged).challenge;
    expect(reset, isA<PasswordResetChallenge>());
    expect(await container.read(secureTokenStorageProvider).readSession(), isNull);
    await auth.finishChallenge(reset, '123456', email: 'sam@example.com', password: 'Example1');
    expect(requests.last.data, {
      'email': 'sam@example.com',
      'emailCode': '123456',
      'resetToken': 'reset',
      'newPassword': 'Example1',
      'confirmPassword': 'Example1',
    });
    final totp = (container.read(authStateProvider) as AuthChallenged).challenge;
    expect(totp, isA<AuthenticatorChallenge>());
    expect(await container.read(secureTokenStorageProvider).readSession(), isNull);
    await auth.finishChallenge(totp, '456123');
    expect(requests.last.data, {'totpToken': 'challenge', 'code': '456123'});
    expect(container.read(authStateProvider), isA<AuthAuthenticated>());
    expect((await container.read(secureTokenStorageProvider).readSession())!.loginId, 'SAM');
  });

  Future<void> open(WidgetTester tester, {bool recovery = false}) async {
    await tester.binding.setSurfaceSize(const Size(360, 740));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: ResetPasswordPage(
            username: 'SAM',
            challenge: recovery ? null : const PasswordResetChallenge('SAM', 'reset'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  testWidgets('must verify, then changing address clears proof and typed password', (tester) async {
    await open(tester);
    await tester.enterText(find.byType(TextField).first, 'sam@example.com');
    await tester.pump();
    await tap(tester, 'Send Code');
    expect(find.text('New password'), findsNothing);
    expect(tester.widget<OutlinedButton>(find.byType(OutlinedButton)).onPressed, isNull);
    await tester.enterText(find.byType(TextField).last, '123456');
    await tester.pump();
    await tap(tester, 'Verify');
    expect(requests.last.path, '/auth/reset-password/email-code/verify');
    expect(requests.last.data, {'resetToken': 'reset', 'email': 'sam@example.com', 'emailCode': '123456'});
    expect(find.text('Email verified'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(1), 'Example1');
    await tester.enterText(find.byType(TextField).first, 'other@example.com');
    await tester.pumpAndSettle();
    expect(find.text('Email verified'), findsNothing);
    expect(find.text('New password'), findsNothing);
    expect(tester.widget<OutlinedButton>(find.byType(OutlinedButton)).onPressed, isNotNull);
  });

  testWidgets('expired code cannot reveal passwords and permits sending again', (tester) async {
    await open(tester);
    await tester.enterText(find.byType(TextField).first, 'sam@example.com');
    await tester.pump();
    await tap(tester, 'Send Code');
    expiry = DateTime.now().subtract(const Duration(seconds: 1));
    await tester.enterText(find.byType(TextField).last, '123456');
    await tester.pump();
    await tap(tester, 'Verify');
    expect(find.text('New password'), findsNothing);
    expect(find.textContaining('expired'), findsOneWidget);
    expect(tester.widget<OutlinedButton>(find.byType(OutlinedButton)).onPressed, isNotNull);
  });

  testWidgets('recovery uses saved address and requires second factor when requested', (tester) async {
    await open(tester, recovery: true);
    expect(find.byType(TextField), findsNothing);
    await tap(tester, 'Send Code');
    expect(requests.last.data, {'username': 'SAM'});
    await tester.enterText(find.byType(TextField), '123456');
    await tester.pump();
    await tap(tester, 'Verify');
    expect(find.text('Authenticator or recovery code'), findsOneWidget);
    expect(find.text('New password'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
