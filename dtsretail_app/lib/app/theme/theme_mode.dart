import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/storage/theme_mode_storage.dart';

/// Light, dark or the device's own setting. Starts from the last choice; the
/// app saves each change.
final themeModeProvider = StateProvider<ThemeMode>(
  (ref) => ref.watch(themeModeStorageProvider).asData?.value.read() ?? ThemeMode.light,
);
