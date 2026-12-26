import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ThemeModeStorage {
  ThemeModeStorage(this._prefs);

  final SharedPreferences _prefs;
  static const _key = 'theme_mode';

  ThemeMode? read() => ThemeMode.values.asNameMap()[_prefs.getString(_key)];

  Future<void> save(ThemeMode mode) => _prefs.setString(_key, mode.name);
}

final themeModeStorageProvider = FutureProvider<ThemeModeStorage>(
  (ref) async => ThemeModeStorage(await SharedPreferences.getInstance()),
);
