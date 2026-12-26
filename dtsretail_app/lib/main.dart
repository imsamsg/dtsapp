import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'app/app.dart';
import 'core/storage/reinstall_cleanup.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final container = ProviderContainer();
  try {
    await clearSignInFromDeletedApp(container);
  } catch (error) {
    // Tried again at the next start; must not stop the app from opening.
    debugPrint('Could not clear the old sign-in: $error');
  }
  runApp(UncontrolledProviderScope(container: container, child: const DtsRetailApp()));
}
