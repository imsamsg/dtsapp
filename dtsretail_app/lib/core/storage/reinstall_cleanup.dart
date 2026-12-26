import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'saved_credentials_storage.dart';
import 'secure_token_storage.dart';

/// Forgets the sign-in left by a deleted copy of the app. iPhones keep it after
/// the app is deleted, so the next person to install it would be signed in.
Future<void> clearSignInFromDeletedApp(ProviderContainer container) async {
  if (defaultTargetPlatform != TargetPlatform.iOS) return;
  const key = 'has_run_before';
  final prefs = await SharedPreferences.getInstance();
  if (prefs.getBool(key) ?? false) return;
  await container.read(secureTokenStorageProvider).clear();
  await container.read(savedCredentialsStorageProvider).clear();
  await prefs.setBool(key, true);
}
