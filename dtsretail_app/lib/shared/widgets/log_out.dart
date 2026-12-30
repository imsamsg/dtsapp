import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../features/authentication/presentation/providers/auth_providers.dart';

/// Asks first, so a stray tap does not end the session, then signs out.
Future<void> confirmLogOut(BuildContext context, WidgetRef ref) async {
  final sure = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: const Text('Log out?'),
      content: const Text('You will need to sign in again to use the app.'),
      actions: [
        TextButton(onPressed: () => Navigator.of(dialog).pop(false), child: const Text('Cancel')),
        FilledButton(
          key: const Key('logout_confirm'),
          onPressed: () => Navigator.of(dialog).pop(true),
          child: const Text('Log out'),
        ),
      ],
    ),
  );
  if (sure == true) await ref.read(authStateProvider.notifier).logout();
}
