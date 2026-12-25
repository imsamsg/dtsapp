import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

typedef SavedCredentials = ({String username, String password});

/// The sign-in that a fingerprint or face unlocks. Encrypted with a key held
/// by the phone's secure hardware, and never copied to another device.
class SavedCredentialsStorage {
  SavedCredentialsStorage(this._storage);

  final FlutterSecureStorage _storage;
  static const _key = 'biometric_credentials_json';

  Future<void> save(SavedCredentials credentials) {
    return _storage.write(
      key: _key,
      value: jsonEncode({'username': credentials.username, 'password': credentials.password}),
    );
  }

  Future<SavedCredentials?> read() async {
    final raw = await _storage.read(key: _key);
    if (raw == null) return null;
    final map = jsonDecode(raw) as Map<String, dynamic>;
    return (username: map['username'] as String, password: map['password'] as String);
  }

  Future<void> clear() => _storage.delete(key: _key);
}

final savedCredentialsStorageProvider = Provider(
  (ref) => SavedCredentialsStorage(
    const FlutterSecureStorage(iOptions: IOSOptions(accessibility: KeychainAccessibility.unlocked_this_device)),
  ),
);
