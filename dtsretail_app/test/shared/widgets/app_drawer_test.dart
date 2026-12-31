import 'package:dtsretail_app/features/authentication/domain/entities/auth_session.dart';
import 'package:dtsretail_app/features/authentication/domain/entities/company_option.dart';
import 'package:dtsretail_app/features/authentication/presentation/providers/auth_providers.dart';
import 'package:dtsretail_app/features/startup/startup_page.dart';
import 'package:dtsretail_app/shared/widgets/app_drawer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Auth extends StateNotifier<AuthState> implements AuthStateNotifier {
  bool loggedOut = false;

  @override
  Future<void> logout() async => loggedOut = true;

  _Auth()
    : super(
        AuthAuthenticated(
          AuthSession(
            loginId: 'SAM',
            firstName: 'Sam',
            lastName: 'Tan',
            fullName: 'Sam Tan',
            companyId: 'BAS',
            branchId: 'BAS1',
            roleName: 'STAFF',
            features: const [],
            accessToken: 'a',
            refreshToken: 'r',
            accessTokenExpiresAt: DateTime(2100),
          ),
        ),
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _first = CompanyOption(companyId: 'BAS', branchId: 'BAS1', name: 'First Co', roleName: 'Admin', isCurrent: true);
const _second = CompanyOption(companyId: 'XYZ', branchId: 'X1', name: 'Second Co', roleName: 'Clerk', isCurrent: false);

void main() {
  Future<_Auth> openDrawer(WidgetTester tester, List<CompanyOption> companies) async {
    final auth = _Auth();
    final scaffold = GlobalKey<ScaffoldState>();
    await tester.binding.setSurfaceSize(const Size(400, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith((ref) => auth),
          appVersionProvider.overrideWith((ref) async => '1.4.0'),
          companiesProvider.overrideWith((ref) async => companies),
        ],
        child: MaterialApp(
          home: Scaffold(
            key: scaffold,
            drawer: const AppDrawer(currentPath: '/dashboard'),
          ),
        ),
      ),
    );
    scaffold.currentState!.openDrawer();
    await tester.pumpAndSettle();
    return auth;
  }

  testWidgets('switches between the assigned companies', (tester) async {
    await openDrawer(tester, const [_first, _second]);
    expect(find.text('Switch warehouse'), findsNothing);
    await tester.tap(find.text('Switch company'));
    await tester.pumpAndSettle();
    expect(find.text('Second Co'), findsOneWidget);
  });

  testWidgets('has no company switch for a user with one company', (tester) async {
    await openDrawer(tester, const [_first]);
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Switch company'), findsNothing);
  });

  testWidgets('logs out from the menu after asking', (tester) async {
    final auth = await openDrawer(tester, const [_first]);
    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();
    expect(find.text('Log out?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('logout_confirm')));
    await tester.pumpAndSettle();
    expect(auth.loggedOut, isTrue);
  });

  testWidgets('shows the server status and the app version at the bottom', (tester) async {
    await openDrawer(tester, const [_first]);
    final footer = find.byKey(const Key('menu_server_status'));
    expect(find.descendant(of: footer, matching: find.text('Version 1.4.0')), findsOneWidget);
    expect(find.descendant(of: footer, matching: find.text('Checking')), findsOneWidget);
    expect(tester.getRect(footer).bottom, greaterThan(900));
  });
}
