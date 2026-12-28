import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/theme/app_theme.dart';
import '../../core/services/barcode_scanner_service.dart';
import '../../features/guided_tour/tour_targets.dart';

class AppBottomNavigation extends ConsumerWidget {
  const AppBottomNavigation({super.key, required this.currentPath});

  final String currentPath;

  static const _items = [
    (Icons.grid_view_rounded, 'Home', '/dashboard'),
    (Icons.fact_check_outlined, 'Count', '/stock-counts'),
    (Icons.qr_code_scanner_rounded, 'Scan', null),
    (Icons.local_shipping_outlined, 'Receive', '/receive'),
    (Icons.inventory_2_outlined, 'Products', '/products'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
            height: 68,
            child: Row(
              children: [
                for (final (icon, label, path) in _items)
                  Expanded(
                    child: path == null
                        ? TourTarget(
                            id: TourTargetId.scan,
                            child: _ScanButton(onTap: () => scanProduct(context, ref)),
                          )
                        : _NavItem(
                            icon: icon,
                            label: label,
                            // Picks, POS shifts and settings live in the drawer.
                            selected: currentPath.startsWith(path),
                            onTap: () {
                              if (currentPath != path) context.go(path);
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

/// Scans a barcode and lists the products that carry it.
Future<void> scanProduct(BuildContext context, WidgetRef ref) async {
  final barcode = await ref.read(barcodeScannerServiceProvider).scan(context);
  if (barcode != null && context.mounted) {
    context.push(Uri(path: '/products', queryParameters: {'barcode': barcode}).toString());
  }
}

class _ScanButton extends StatelessWidget {
  const _ScanButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Tooltip(
        message: 'Scan barcode',
        child: Material(
          color: context.tokens.fill,
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            child: const SizedBox.square(
              dimension: 52,
              child: Icon(Icons.qr_code_scanner_rounded, color: Colors.white, size: 26),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({required this.icon, required this.label, required this.selected, required this.onTap});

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
              style: TextStyle(color: color, fontSize: 11, fontWeight: selected ? FontWeight.w600 : FontWeight.w500),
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
