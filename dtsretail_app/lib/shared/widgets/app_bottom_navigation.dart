import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../app/theme/app_theme.dart';

class AppBottomNavigation extends StatelessWidget {
  const AppBottomNavigation({super.key, required this.currentPath});

  final String currentPath;

  static const _items = [
    (Icons.grid_view_rounded, 'Home', '/dashboard'),
    (Icons.inventory_2_outlined, 'Products', '/products'),
    (Icons.fact_check_outlined, 'Counts', '/stock-counts'),
    (Icons.local_shipping_outlined, 'Picks', '/stock-picks'),
    (Icons.menu_rounded, 'More', null),
  ];

  /// Index of the active destination; routes without their own tab (POS,
  /// settings) belong to More.
  int get _index {
    for (var i = 0; i < _items.length - 1; i++) {
      if (currentPath.startsWith(_items[i].$3!)) return i;
    }
    return _items.length - 1;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Material(
      color: t.surface,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: t.border)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 64,
            child: Row(
              children: [
                for (var i = 0; i < _items.length; i++)
                  Expanded(
                    child: _NavItem(
                      icon: _items[i].$1,
                      label: _items[i].$2,
                      selected: i == _index,
                      onTap: () {
                        final path = _items[i].$3;
                        if (path == null) {
                          Scaffold.of(context).openDrawer();
                        } else if (currentPath != path) {
                          context.go(path);
                        }
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final color = selected ? t.primary : t.muted;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 22, color: color),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
            const SizedBox(height: 4),
            Container(
              width: 24,
              height: 3,
              decoration: BoxDecoration(
                color: selected ? t.fill : Colors.transparent,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
