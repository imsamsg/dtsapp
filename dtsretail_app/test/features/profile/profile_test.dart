import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dtsretail_app/app/theme/app_theme.dart';
import 'package:dtsretail_app/features/authentication/domain/entities/auth_session.dart';
import 'package:dtsretail_app/features/authentication/presentation/providers/auth_providers.dart';
import 'package:dtsretail_app/features/profile/access_list.dart';
import 'package:dtsretail_app/features/profile/my_profile_page.dart';
import 'package:dtsretail_app/features/profile/profile_api.dart';
import 'package:dtsretail_app/features/profile/staff_page.dart';
import 'package:dtsretail_app/features/profile/user_avatar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Auth extends StateNotifier<AuthState> implements AuthStateNotifier {
  _Auth()
    : super(
        AuthAuthenticated(
          AuthSession(
            loginId: 'SYED',
            firstName: 'Syed',
            lastName: 'Ali',
            fullName: 'Syed Ali',
            companyId: 'DTS',
            branchId: 'HQ',
            roleName: 'MANAGER',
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

class _FakeApi extends ProfileApi {
  _FakeApi({this.admin = false}) : super(Dio());

  final bool admin;
  String email = 'syed@example.com';
  String phone = '';
  final calls = <String>[];
  Set<String> ravisRoles = {'CASHIER'};

  @override
  Future<MyProfile> profile() async => MyProfile(
    loginId: 'SYED',
    fullName: 'Syed Ali',
    email: email,
    emailVerified: email.isNotEmpty,
    phone: phone,
    roles: const ['MANAGER'],
    permissions: const ['PRODUCT_VIEW', 'PRODUCT_EDIT', 'STOCKCOUNT_CREATE'],
    canManageStaff: admin,
  );

  @override
  Future<Uint8List?> avatar() async => null;

  @override
  Future<void> setPhone(String phone) async {
    calls.add('phone:$phone');
    this.phone = phone;
  }

  @override
  Future<void> sendEmailCode(String email) async => calls.add('code:$email');

  @override
  Future<void> verifyEmail(String email, String code) async {
    calls.add('verify:$email:$code');
    this.email = email;
  }

  @override
  Future<List<RoleOption>> roles() async => const [
    RoleOption(code: 'CASHIER', name: 'Cashier', permissionCount: 1, userCount: 4),
    RoleOption(code: 'MANAGER', name: 'Store manager', permissionCount: 3, userCount: 1),
  ];

  @override
  Future<List<PermissionInfo>> permissionCatalog() async => const [
    PermissionInfo(code: 'PRODUCT_VIEW', name: 'View products', resource: 'Products', action: 'VIEW'),
    PermissionInfo(code: 'PRODUCT_EDIT', name: 'Edit products', resource: 'Products', action: 'EDIT'),
    PermissionInfo(code: 'STOCKCOUNT_CREATE', name: 'Create counts', resource: 'Stock counts', action: 'CREATE'),
    PermissionInfo(code: 'POS_VIEW', name: 'View shifts', resource: 'POS shifts', action: 'VIEW'),
  ];

  @override
  Future<Set<String>> rolePermissions(String roleCode) async =>
      roleCode == 'CASHIER' ? {'POS_VIEW'} : {'PRODUCT_VIEW', 'PRODUCT_EDIT', 'STOCKCOUNT_CREATE'};

  @override
  Future<List<StaffMember>> staff(String search) async => [
    StaffMember(loginId: 'RAVI', name: 'Ravi Kumar', enabled: true, roleCodes: ravisRoles.toList()),
  ];

  @override
  Future<StaffAccess> staffAccess(String loginId) async =>
      StaffAccess(loginId: loginId, roleCodes: ravisRoles, authVersion: 7);

  @override
  Future<void> saveRoles(StaffAccess access, Set<String> roleCodes) async {
    calls.add('roles:${access.loginId}:${access.authVersion}:${(roleCodes.toList()..sort()).join(',')}');
    ravisRoles = roleCodes;
  }
}

Future<void> _pump(WidgetTester tester, _FakeApi api, Widget page) async {
  await tester.binding.setSurfaceSize(const Size(420, 1400));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authStateProvider.overrideWith((ref) => _Auth()),
        profileApiProvider.overrideWithValue(api),
      ],
      child: MaterialApp(theme: appThemeLight, home: page),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  test('initials take the first and last word', () {
    expect(initialsOf('Syed Ali'), 'SA');
    expect(initialsOf('Ravi Kumar Nair'), 'RN');
    expect(initialsOf('admin'), 'AD');
    expect(initialsOf('  '), '?');
  });

  test('permissions are grouped by screen with readable actions', () {
    final catalog = {
      'A': const PermissionInfo(code: 'A', name: 'View products', resource: 'Products', action: 'VIEW'),
      'B': const PermissionInfo(code: 'B', name: 'See cost', resource: 'Products', action: 'COST_VIEW'),
    };
    expect(AccessList.group(['B', 'A', 'ODD_ONE'], catalog), {
      'Products': ['Cost View', 'View'],
      'Other': ['Odd One'],
    });
  });

  testWidgets('My profile shows the person, role, contact and access', (tester) async {
    await _pump(tester, _FakeApi(), const MyProfilePage());
    expect(find.text('Syed Ali'), findsOneWidget);
    expect(find.text('SYED · DTS · HQ'), findsOneWidget);
    expect(find.text('Store manager'), findsOneWidget);
    expect(find.text('syed@example.com'), findsOneWidget);
    expect(find.text('Verified'), findsOneWidget);
    expect(find.text('Add a phone number'), findsOneWidget);
    expect(find.text('Products'), findsOneWidget);
    expect(find.text('Stock counts'), findsOneWidget);
    // Not an admin: no staff link.
    expect(find.byKey(const Key('staff_row')), findsNothing);
  });

  testWidgets('profile offers email reset separately from changing a known password', (tester) async {
    await _pump(tester, _FakeApi(), const MyProfilePage());
    expect(find.text('Change password'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('reset_password_row')));
    await tester.tap(find.byKey(const Key('reset_password_row')));
    await tester.pumpAndSettle();
    expect(find.textContaining('syed@example.com'), findsOneWidget);
    expect(find.text('Send Code'), findsOneWidget);
    expect(find.text('New password'), findsNothing);
  });

  testWidgets('saving a phone number updates the profile', (tester) async {
    final api = _FakeApi();
    await _pump(tester, api, const MyProfilePage());
    await tester.tap(find.byKey(const Key('phone_row')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('phone_field')), 'abc');
    await tester.tap(find.byKey(const Key('sheet_action')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('sheet_error')), findsOneWidget);
    expect(api.calls, isEmpty);

    await tester.enterText(find.byKey(const Key('phone_field')), '+65 9123 4567');
    await tester.tap(find.byKey(const Key('sheet_action')));
    await tester.pumpAndSettle();
    expect(api.calls, ['phone:+65 9123 4567']);
    expect(find.text('+65 9123 4567'), findsOneWidget);
  });

  testWidgets('changing the email sends a code, then saves after verifying', (tester) async {
    final api = _FakeApi();
    await _pump(tester, api, const MyProfilePage());
    await tester.tap(find.byKey(const Key('email_row')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('email_field')), 'new@example.com');
    await tester.tap(find.byKey(const Key('sheet_action')));
    await tester.pumpAndSettle();
    expect(api.calls, ['code:new@example.com']);
    await tester.enterText(find.byKey(const Key('code_field')), '123456');
    await tester.tap(find.byKey(const Key('sheet_action')));
    await tester.pumpAndSettle();
    expect(api.calls.last, 'verify:new@example.com:123456');
    expect(find.text('new@example.com'), findsOneWidget);
  });

  testWidgets('admins see the staff link', (tester) async {
    await _pump(tester, _FakeApi(admin: true), const MyProfilePage());
    expect(find.byKey(const Key('staff_row')), findsOneWidget);
  });

  testWidgets('an admin changes a staff member role; permissions follow the role', (tester) async {
    final api = _FakeApi(admin: true);
    await _pump(tester, api, const StaffPage());
    expect(find.text('Ravi Kumar'), findsOneWidget);
    expect(find.text('RAVI · Cashier'), findsOneWidget);

    await tester.tap(find.byKey(const Key('staff_RAVI')));
    await tester.pumpAndSettle();
    expect(find.text('POS shifts'), findsOneWidget);
    final save = find.byKey(const Key('save_roles'));
    expect(tester.widget<FilledButton>(save).onPressed, isNull, reason: 'nothing changed yet');

    await tester.tap(find.byKey(const Key('role_CASHIER')));
    await tester.tap(find.byKey(const Key('role_MANAGER')));
    await tester.pumpAndSettle();
    expect(find.text('Products'), findsOneWidget);
    expect(find.text('POS shifts'), findsNothing);
    expect(find.byType(Switch), findsNothing, reason: 'permissions are read-only');

    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(api.calls, ['roles:RAVI:7:MANAGER']);
    expect(find.text('RAVI · Store manager'), findsOneWidget);
  });
}
