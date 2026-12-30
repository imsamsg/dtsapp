import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/api/api_call_guard.dart';
import '../../core/api/dio_client.dart';
import '../authentication/presentation/providers/auth_providers.dart';
import 'test_runner_stub.dart' if (dart.library.io) 'test_runner_io.dart';

/// The signed-in user as GET /auth/profile describes them.
class MyProfile {
  const MyProfile({
    required this.loginId,
    required this.fullName,
    required this.email,
    required this.emailVerified,
    required this.phone,
    required this.roles,
    required this.permissions,
    required this.canManageStaff,
  });

  factory MyProfile.fromJson(Map<String, dynamic> json) => MyProfile(
    loginId: _text(json['loginId']),
    fullName: _text(json['fullName']).trim(),
    email: _text(json['email']),
    emailVerified: json['emailVerified'] == true,
    phone: _text(json['phone']),
    roles: _strings(json['roles']),
    permissions: _strings(json['permissions']),
    canManageStaff: json['canManageUserAccess'] == true,
  );

  final String loginId;
  final String fullName;
  final String email;
  final bool emailVerified;
  final String phone;
  final List<String> roles;
  final List<String> permissions;
  final bool canManageStaff;
}

/// A role an admin can give to staff.
class RoleOption {
  const RoleOption({required this.code, required this.name, required this.permissionCount, required this.userCount});

  factory RoleOption.fromJson(Map<String, dynamic> json) => RoleOption(
    code: _text(json['roleCode']),
    name: _text(json['roleName']).isEmpty ? _text(json['roleCode']) : _text(json['roleName']),
    permissionCount: (json['permissionCount'] as num?)?.toInt() ?? 0,
    userCount: (json['userCount'] as num?)?.toInt() ?? 0,
  );

  final String code;
  final String name;
  final int permissionCount;
  final int userCount;
}

/// One permission, with the screen it belongs to and what it allows there.
class PermissionInfo {
  const PermissionInfo({required this.code, required this.name, required this.resource, required this.action});

  factory PermissionInfo.fromJson(Map<String, dynamic> json) {
    final code = _text(json['permissionCode']);
    return PermissionInfo(
      code: code,
      name: _text(json['permissionName']).isEmpty ? code : _text(json['permissionName']),
      resource: _text(json['resourceName']).isEmpty ? 'Other' : _text(json['resourceName']),
      action: _text(json['actionType']),
    );
  }

  final String code;
  final String name;
  final String resource;
  final String action;
}

/// A row of the staff list.
class StaffMember {
  const StaffMember({required this.loginId, required this.name, required this.enabled, required this.roleCodes});

  factory StaffMember.fromJson(Map<String, dynamic> json) {
    final name = '${_text(json['firstName'])} ${_text(json['lastName'])}'.trim();
    return StaffMember(
      loginId: _text(json['loginId']),
      name: name.isEmpty ? _text(json['loginId']) : name,
      enabled: json['enabled'] != false,
      roleCodes: _strings(json['roleCodes']),
    );
  }

  final String loginId;
  final String name;
  final bool enabled;
  final List<String> roleCodes;
}

/// A staff member's roles, and the version the server needs back to save them.
class StaffAccess {
  const StaffAccess({required this.loginId, required this.roleCodes, required this.authVersion});

  final String loginId;
  final Set<String> roleCodes;
  final int authVersion;
}

/// Calls behind My profile and Staff.
class ProfileApi {
  ProfileApi(this._dio);

  final Dio _dio;

  /// Roles and permissions of the stock app (Inventory module).
  static const module = 'INV';
  static const _admin = '/admin/user-access';

  Future<MyProfile> profile() => guardApiCall(() async {
    final response = await _dio.get('/auth/profile');
    return MyProfile.fromJson(response.data as Map<String, dynamic>);
  });

  /// The profile picture, or null when there is none.
  Future<Uint8List?> avatar() => guardApiCall(() async {
    final response = await _dio.get<List<int>>('/me/avatar', options: Options(responseType: ResponseType.bytes));
    final bytes = response.data;
    final type = response.headers.value(Headers.contentTypeHeader) ?? '';
    if (response.statusCode == 204 || bytes == null || bytes.isEmpty || !type.startsWith('image/')) return null;
    return Uint8List.fromList(bytes);
  });

  Future<void> uploadAvatar(List<int> bytes, String name) => guardApiCall(() async {
    final lower = name.toLowerCase();
    final type = lower.endsWith('.png')
        ? DioMediaType('image', 'png')
        : lower.endsWith('.webp')
        ? DioMediaType('image', 'webp')
        : DioMediaType('image', 'jpeg');
    final form = FormData.fromMap({'file': MultipartFile.fromBytes(bytes, filename: name, contentType: type)});
    await _dio.put('/me/avatar', data: form);
  });

  Future<void> removeAvatar() => guardApiCall(() => _dio.delete('/me/avatar'));

  Future<void> sendEmailCode(String email) => guardApiCall(() => _dio.post('/auth/email/code', data: {'email': email}));

  Future<void> verifyEmail(String email, String code) =>
      guardApiCall(() => _dio.post('/auth/email/verify', data: {'email': email, 'code': code}));

  Future<void> setPhone(String phone) => guardApiCall(() => _dio.put('/me/phone', data: {'phone': phone}));

  Future<void> changePassword({required String current, required String next}) => guardApiCall(
    () => _dio.post(
      '/auth/change-password',
      data: {'currentPassword': current, 'newPassword': next, 'confirmPassword': next},
    ),
  );

  Future<List<RoleOption>> roles() => guardApiCall(() async {
    final response = await _dio.get('$_admin/roles', queryParameters: {'module': module});
    return _list(response.data).map(RoleOption.fromJson).toList();
  });

  Future<List<PermissionInfo>> permissionCatalog() => guardApiCall(() async {
    final response = await _dio.get('$_admin/permissions', queryParameters: {'module': module});
    return _list(response.data).map(PermissionInfo.fromJson).toList();
  });

  Future<Set<String>> rolePermissions(String roleCode) => guardApiCall(() async {
    final response = await _dio.get('$_admin/roles/${Uri.encodeComponent(roleCode)}');
    return _strings((_data(response.data) as Map<String, dynamic>)['permissionCodes']).toSet();
  });

  Future<List<StaffMember>> staff(String search) => guardApiCall(() async {
    final response = await _dio.get('$_admin/users', queryParameters: {'search': search, 'page': 0, 'size': 50});
    final page = _data(response.data) as Map<String, dynamic>;
    return _list(page['content']).map(StaffMember.fromJson).toList();
  });

  Future<StaffAccess> staffAccess(String loginId) => guardApiCall(() async {
    final response = await _dio.get('$_admin/users/${Uri.encodeComponent(loginId)}');
    final json = _data(response.data) as Map<String, dynamic>;
    return StaffAccess(
      loginId: loginId,
      roleCodes: _strings(json['roleCodes']).toSet(),
      authVersion: (json['authVersion'] as num?)?.toInt() ?? 0,
    );
  });

  Future<void> saveRoles(StaffAccess access, Set<String> roleCodes) => guardApiCall(
    () => _dio.put(
      '$_admin/users/${Uri.encodeComponent(access.loginId)}/module-roles',
      data: {'moduleCode': module, 'expectedAuthVersion': access.authVersion, 'roleCodes': roleCodes.toList()},
    ),
  );
}

/// The admin endpoints wrap their answer as {success, data}.
Object? _data(Object? body) => body is Map && body.containsKey('data') ? body['data'] : body;

List<Map<String, dynamic>> _list(Object? body) {
  final value = _data(body);
  return value is List ? value.whereType<Map<String, dynamic>>().toList() : const [];
}

String _text(Object? value) => value?.toString() ?? '';

List<String> _strings(Object? value) => value is List ? value.map((e) => e.toString()).toList() : const [];

final profileApiProvider = Provider((ref) => ProfileApi(ref.watch(dioClientProvider)));

/// Watching the signed-in user makes these reload after a switch of user.
String? _loginId(Ref ref) {
  final auth = ref.watch(authStateProvider);
  return auth is AuthAuthenticated ? auth.session.loginId : null;
}

/// Roles and permissions belong to a company, so this reloads after a switch.
final myProfileProvider = FutureProvider.autoDispose<MyProfile?>((ref) {
  final company = ref.watch(
    authStateProvider.select((auth) => auth is AuthAuthenticated ? auth.session.companyId : null),
  );
  if (_loginId(ref) == null || company == null) return null;
  return ref.watch(profileApiProvider).profile();
});

/// Whether page headers load the picture. Off under `flutter test`, where
/// page tests have no server and a request would leave timers behind.
final avatarFetchEnabledProvider = Provider<bool>((ref) => kIsWeb || !runningUnderFlutterTest);

/// The signed-in user's picture; kept while signed in so every page header
/// shows it without asking again.
final myAvatarProvider = FutureProvider<Uint8List?>((ref) async {
  if (_loginId(ref) == null || !ref.watch(avatarFetchEnabledProvider)) return null;
  try {
    return await ref.watch(profileApiProvider).avatar();
  } catch (_) {
    return null; // Initials are shown instead.
  }
});

final roleOptionsProvider = FutureProvider.autoDispose((ref) => ref.watch(profileApiProvider).roles());

final permissionCatalogProvider = FutureProvider.autoDispose<Map<String, PermissionInfo>>((ref) async {
  final list = await ref.watch(profileApiProvider).permissionCatalog();
  return {for (final permission in list) permission.code: permission};
});

final rolePermissionsProvider = FutureProvider.autoDispose.family<Set<String>, String>(
  (ref, roleCode) => ref.watch(profileApiProvider).rolePermissions(roleCode),
);

final staffSearchProvider = FutureProvider.autoDispose.family<List<StaffMember>, String>(
  (ref, search) => ref.watch(profileApiProvider).staff(search),
);
