import 'package:flutter/material.dart';
import '../../app/theme/app_theme.dart';

/// Ways to put the keyboard away on every screen: a bar above the keyboard,
/// or a tap on an empty spot. [KeyboardHidingScrollBehavior] adds scrolling.
class KeyboardDismisser extends StatelessWidget {
  const KeyboardDismisser({super.key, required this.child});

  final Widget child;

  static const barHeight = 40.0;

  static void _hide() => FocusManager.instance.primaryFocus?.unfocus();

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final media = MediaQuery.of(context);
    final keyboard = media.viewInsets.bottom;
    final open = keyboard > 0;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      excludeFromSemantics: true,
      onTap: open ? _hide : null,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Screens lay out above the bar, so it never covers a button.
          MediaQuery(
            data: media.copyWith(viewInsets: media.viewInsets.copyWith(bottom: open ? keyboard + barHeight : 0)),
            child: child,
          ),
          if (open)
            Positioned(
              left: 0,
              right: 0,
              bottom: keyboard,
              height: barHeight,
              child: Material(
                color: t.surface,
                shape: Border(top: BorderSide(color: t.border)),
                child: SafeArea(
                  top: false,
                  bottom: false,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      key: const Key('hide_keyboard'),
                      onPressed: _hide,
                      icon: const Icon(Icons.keyboard_hide_outlined, size: 20),
                      label: const Text('Hide keyboard'),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Puts the keyboard away when the user scrolls.
class KeyboardHidingScrollBehavior extends MaterialScrollBehavior {
  const KeyboardHidingScrollBehavior();

  @override
  ScrollViewKeyboardDismissBehavior getKeyboardDismissBehavior(BuildContext context) =>
      ScrollViewKeyboardDismissBehavior.onDrag;
}
