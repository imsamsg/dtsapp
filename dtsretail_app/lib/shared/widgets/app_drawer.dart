import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/theme/app_theme.dart';
import '../../features/authentication/presentation/providers/auth_providers.dart';
import '../warehouse/current_warehouse.dart';
import 'app_components.dart';
import 'warehouse_picker_sheet.dart';

class AppDrawer extends ConsumerWidget {
  const AppDrawer({super.key, required this.currentPath});

  final String currentPath;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final auth = ref.watch(authStateProvider);
    final session = auth is AuthAuthenticated ? auth.session : null;

    return Drawer(
      backgroundColor: t.surface,
      width: MediaQuery.of(context).size.width * .82,
      shape: const RoundedRectangleBorder(),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
          children: [
            Row(
              children: [
                Text(
                  'DTS Retail',
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
                const Spacer(),
                InkWell(
                  onTap: () => Navigator.of(context).pop(),
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.close_rounded, color: t.text),
                        Text(
                          'Close',
                          style: TextStyle(color: t.text, fontSize: 10),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            if (session != null) ...[
              const SizedBox(height: 12),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      session.fullName,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${session.roleName} · ${session.branchId}',
                      style: TextStyle(color: t.muted, fontSize: 13),
                    ),
                    const SizedBox(height: 10),
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: StatusPill(
                        label: 'Active session',
                        tone: AppTone.success,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 20),
            Text(
              'WORKSPACE',
              style: TextStyle(
                color: t.muted,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            _DrawerItem(
              icon: Icons.grid_view_rounded,
              label: 'Overview',
              selected: currentPath == '/dashboard',
              onTap: () => _navigate(context, '/dashboard'),
            ),
            _DrawerItem(
              icon: Icons.inventory_2_outlined,
              label: 'Products',
              selected: currentPath.startsWith('/products'),
              onTap: () => _navigate(context, '/products'),
            ),
            _DrawerItem(
              icon: Icons.fact_check_outlined,
              label: 'Stock counts',
              selected: currentPath.startsWith('/stock-counts'),
              onTap: () => _navigate(context, '/stock-counts'),
            ),
            _DrawerItem(
              icon: Icons.move_to_inbox_outlined,
              label: 'Purchase receive',
              selected: currentPath.startsWith('/receive'),
              onTap: () => _navigate(context, '/receive'),
            ),
            _DrawerItem(
              icon: Icons.local_shipping_outlined,
              label: 'Stock picks',
              selected: currentPath.startsWith('/stock-picks'),
              onTap: () => _navigate(context, '/stock-picks'),
            ),
            _DrawerItem(
              icon: Icons.desktop_windows_outlined,
              label: 'POS shifts',
              selected: currentPath.startsWith('/pos-shifts'),
              onTap: () => _navigate(context, '/pos-shifts'),
            ),
            if (session != null)
              _DrawerItem(
                icon: Icons.warehouse_outlined,
                label: 'Switch warehouse',
                selected: false,
                onTap: () {
                  Navigator.of(context).pop();
                  showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => WarehousePickerSheet(
                      companyId: session.companyId,
                      branchId: session.branchId,
                      title: 'Choose warehouse',
                      confirmLabel: 'Use warehouse',
                      allowAll: true,
                      initialCode: ref.read(currentWarehouseProvider),
                      onWarehouseSelected: (c) =>
                          ref.read(currentWarehouseProvider.notifier).state = c,
                      onAllSelected: () =>
                          ref.read(currentWarehouseProvider.notifier).state =
                              null,
                    ),
                  );
                },
              ),
            const Divider(height: 28),
            _DrawerItem(
              icon: Icons.settings_outlined,
              label: 'Settings',
              selected: currentPath.startsWith('/settings'),
              onTap: () => _navigate(context, '/settings'),
            ),
          ],
        ),
      ),
    );
  }

  void _navigate(BuildContext context, String path) {
    Navigator.of(context).pop();
    if (currentPath != path) context.go(path);
  }
}

class _DrawerItem extends StatelessWidget {
  const _DrawerItem({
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
    final color = selected ? t.primary : t.text;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Material(
        color: selected ? t.tint : Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadii.control),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadii.control),
          onTap: onTap,
          child: SizedBox(
            height: 48,
            child: Row(
              children: [
                const SizedBox(width: 12),
                Icon(icon, size: 22, color: selected ? t.primary : t.muted),
                const SizedBox(width: 16),
                Text(
                  label,
                  style: TextStyle(
                    color: color,
                    fontSize: 15,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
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
