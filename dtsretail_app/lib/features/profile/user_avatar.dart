import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/theme/app_theme.dart';
import '../authentication/presentation/providers/auth_providers.dart';
import '../server_status/server_status.dart';
import 'profile_api.dart';

/// Two letters for [name]: first and last word, or the first two letters.
String initialsOf(String name) {
  final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return '?';
  if (words.length == 1) return words.first.characters.take(2).toString().toUpperCase();
  return '${words.first.characters.first}${words.last.characters.first}'.toUpperCase();
}

/// Colour for a person without a picture, the same every time for one name.
Color avatarColorFor(String key) {
  const colors = [
    Color(0xFF4F46E5),
    Color(0xFF0D9488),
    Color(0xFFC2410C),
    Color(0xFF7C3AED),
    Color(0xFF0369A1),
    Color(0xFFBE185D),
    Color(0xFF15803D),
  ];
  final hash = key.codeUnits.fold<int>(0, (sum, unit) => (sum * 31 + unit) & 0x7fffffff);
  return colors[hash % colors.length];
}

/// A round picture, or initials on a colour when there is none.
class UserAvatar extends StatelessWidget {
  const UserAvatar({super.key, required this.name, this.photo, this.size = 36, this.dotColor, this.ring = false});

  final String name;
  final Uint8List? photo;
  final double size;

  /// A small dot at the bottom right, such as green for online.
  final Color? dotColor;

  /// A white ring, for the avatar on a coloured header.
  final bool ring;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final photo = this.photo;
    final face = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: photo == null
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [avatarColorFor(name), Color.lerp(avatarColorFor(name), Colors.black, 0.25)!],
              )
            : null,
        border: Border.all(color: ring ? Colors.white : t.surface, width: ring ? 3 : 2),
        image: photo == null ? null : DecorationImage(image: MemoryImage(photo), fit: BoxFit.cover),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.12), blurRadius: 6, offset: const Offset(0, 2))],
      ),
      alignment: Alignment.center,
      child: photo == null
          ? Text(
              initialsOf(name),
              style: TextStyle(
                color: Colors.white,
                fontSize: size * 0.36,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.3,
              ),
            )
          : null,
    );
    final dot = dotColor;
    if (dot == null) return face;
    final dotSize = (size * 0.28).clamp(9.0, 16.0);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          face,
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: dotSize,
              height: dotSize,
              decoration: BoxDecoration(
                color: dot,
                shape: BoxShape.circle,
                border: Border.all(color: t.surface, width: 2),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The signed-in user's picture at the top right of every page. Opens My profile.
class HeaderAvatar extends ConsumerWidget {
  const HeaderAvatar({super.key});

  static const path = '/profile';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The router always holds the sign-in state; a page on its own (as in
    // tests) has none, and reading it would start a session restore.
    if (!ref.exists(authStateProvider)) return const SizedBox.shrink();
    final auth = ref.watch(authStateProvider);
    if (auth is! AuthAuthenticated) return const SizedBox.shrink();
    final photo = ref.watch(myAvatarProvider).valueOrNull;
    // The app's banner starts the status check; the avatar only reads it, so a
    // page on its own (as in tests) does not start one.
    final state = ref.exists(serverStatusProvider)
        ? ref.watch(serverStatusProvider.select((status) => status.state))
        : ServerState.checking;
    final dot = switch (state) {
      ServerState.online => AppColors.success,
      ServerState.checking => null,
      _ => AppColors.danger,
    };
    return Semantics(
      button: true,
      label: 'My profile',
      child: Tooltip(
        message: 'My profile',
        child: InkResponse(
          key: const Key('header_avatar'),
          radius: 26,
          onTap: () => context.push(path),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: UserAvatar(name: auth.session.fullName, photo: photo, size: 36, dotColor: dot),
          ),
        ),
      ),
    );
  }
}
