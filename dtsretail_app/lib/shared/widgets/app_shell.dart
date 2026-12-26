import 'package:flutter/material.dart';
import 'app_drawer.dart';

/// Keeps the side menu beside every screen on tablets. Phones get the screen
/// alone and open the menu as a drawer.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.currentPath, required this.child});

  final String currentPath;
  final Widget child;

  /// A phone held sideways is wide but too short for a menu that stays open.
  static bool hasRoom(Size size) => size.shortestSide >= 600 && size.width >= 720;

  @override
  Widget build(BuildContext context) {
    if (!hasRoom(MediaQuery.sizeOf(context))) return child;
    return Row(
      children: [
        AppSideMenu(currentPath: currentPath),
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeLeft: true,
            child: DockedMenuScope(child: child),
          ),
        ),
      ],
    );
  }
}

/// Present above a screen when the side menu is already showing beside it.
class DockedMenuScope extends InheritedWidget {
  const DockedMenuScope({super.key, required super.child});

  static bool of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<DockedMenuScope>() != null;

  @override
  bool updateShouldNotify(DockedMenuScope oldWidget) => false;
}
