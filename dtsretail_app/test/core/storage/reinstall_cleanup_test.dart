import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dtsretail_app/core/storage/reinstall_cleanup.dart';
import 'package:dtsretail_app/core/storage/saved_credentials_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<SavedCredentials?> savedAfterStart(TargetPlatform platform, {required bool hasRun}) async {
    debugDefaultTargetPlatformOverride = platform;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    SharedPreferences.setMockInitialValues({if (hasRun) 'has_run_before': true});
    FlutterSecureStorage.setMockInitialValues({});
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final storage = container.read(savedCredentialsStorageProvider);
    await storage.save((username: 'demo', password: 'pass'));
    await clearSignInFromDeletedApp(container);
    return storage.read();
  }

  test('a new install on an iPhone forgets the old sign-in, later starts keep it', () async {
    expect(await savedAfterStart(TargetPlatform.iOS, hasRun: false), isNull);
    expect(await savedAfterStart(TargetPlatform.iOS, hasRun: true), isNotNull);
  });

  test('Android keeps the sign-in when the app is updated', () async {
    expect(await savedAfterStart(TargetPlatform.android, hasRun: false), isNotNull);
  });
}
