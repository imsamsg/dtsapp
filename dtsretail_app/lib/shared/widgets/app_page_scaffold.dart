import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/theme/app_theme.dart';
import '../../features/authentication/presentation/providers/auth_providers.dart';
import '../../features/guided_tour/tour_targets.dart';
import '../../features/server_status/server_status_banner.dart';
import '../warehouse/current_warehouse.dart';
import '../warehouse/warehouse_providers.dart';
import 'app_bottom_navigation.dart';
import 'app_components.dart';
import 'app_drawer.dart';
import 'app_shell.dart';
import 'company_switcher_sheet.dart';
import 'warehouse_picker_sheet.dart';

/// Icon-over-label button used in the Figma header (Menu, Alerts, Edit, ...).
class AppHeaderAction {
  const AppHeaderAction({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.key,
    this.badge = 0,
    this.tourTarget,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final Key? key;

  /// Count shown on the icon. Hidden at zero.
  final int badge;

  /// Marks this button for the guided tour.
  final TourTargetId? tourTarget;
}

/// Shared mobile shell: header (eyebrow + title), warehouse switcher strip,
/// body and bottom navigation. List screens use the menu leading; detail and
/// form screens set [showBack].
class AppPageScaffold extends ConsumerWidget {
  const AppPageScaffold({
    super.key,
    required this.currentPath,
    required this.title,
    required this.body,
    this.eyebrow,
    this.showBack = false,
    this.trailing = const [],
    this.floatingActionButton,
    this.showBottomNav = true,
    this.showWarehouse = true,
    this.bottomBar,
  });

  final String currentPath;
  final String title;
  final String? eyebrow;
  final Widget body;
  final bool showBack;
  final List<AppHeaderAction> trailing;
  final Widget? floatingActionButton;
  final bool showBottomNav;
  final bool showWarehouse;

  /// Sticky area above the bottom navigation (primary action buttons).
  final Widget? bottomBar;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final docked = DockedMenuScope.of(context);
    return TourTargetScope(
      // The tour runs on the overview only.
      enabled: currentPath == '/dashboard',
      child: Scaffold(
      drawer: docked ? null : AppDrawer(currentPath: currentPath),
      floatingActionButton: floatingActionButton,
      body: Column(
        children: [
          Material(
            color: t.surface,
            child: SafeArea(
              bottom: false,
              child: Column(
                children: [
                  _HeaderBar(
                    title: title,
                    eyebrow: eyebrow,
                    showBack: showBack,
                    trailing: trailing,
                  ),
                  if (showWarehouse)
                    const Padding(
                      padding: EdgeInsets.only(left: 12, right: 16),
                      child: Row(
                        children: [
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: TourTarget(
                                id: TourTargetId.workspace,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [_CompanyChip(), Flexible(child: _WarehouseStrip())],
                                ),
                              ),
                            ),
                          ),
                          TourTarget(id: TourTargetId.serverStatus, child: ServerStatusIndicator()),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          Divider(height: 1, color: t.border),
          Expanded(child: body),
          if (bottomBar != null)
            Material(
              color: t.bg,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: bottomBar,
              ),
            ),
        ],
      ),
      bottomNavigationBar: showBottomNav && !docked
          ? AppBottomNavigation(currentPath: currentPath)
          : null,
      ),
    );
  }
}

class _HeaderBar extends StatelessWidget {
  const _HeaderBar({
    required this.title,
    required this.eyebrow,
    required this.showBack,
    required this.trailing,
  });

  final String title;
  final String? eyebrow;
  final bool showBack;
  final List<AppHeaderAction> trailing;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return SizedBox(
      height: 76,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            // The menu is already open beside the screen on tablets.
            if (showBack || !DockedMenuScope.of(context)) _ActionButton(
                action: showBack
                    ? AppHeaderAction(
                        icon: Icons.arrow_back_rounded,
                        label: 'Back',
                        onPressed: () async {
                          // Asks the page first, so a PopScope can hold it.
                          final handled = await Navigator.of(context).maybePop();
                          if (!handled && context.mounted) context.go('/dashboard');
                        },
                      )
                    : AppHeaderAction(
                        icon: Icons.menu_rounded,
                        label: 'Menu',
                        tourTarget: TourTargetId.menu,
                        onPressed: () => Scaffold.of(context).openDrawer(),
                      ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (eyebrow != null)
                    Text(
                      eyebrow!.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: t.muted,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ],
              ),
            ),
            for (final action in trailing) _ActionButton(action: action),
          ],
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({required this.action});

  final AppHeaderAction action;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final target = action.tourTarget;
    final button = InkWell(
      key: action.key,
      onTap: action.onPressed,
      borderRadius: BorderRadius.circular(AppRadii.control),
      child: SizedBox(
        width: 48,
        height: 52,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CountBadge(
              count: action.badge,
              child: Icon(action.icon, size: 21, color: t.text, semanticLabel: action.label),
            ),
            const SizedBox(height: 3),
            Text(
              action.label,
              maxLines: 1,
              style: TextStyle(
                color: t.text,
                fontSize: 10,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
    return target == null ? button : TourTarget(id: target, child: button);
  }
}

class _WarehouseStrip extends ConsumerWidget {
  const _WarehouseStrip();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final auth = ref.watch(authStateProvider);
    if (auth is! AuthAuthenticated) return const SizedBox.shrink();
    final session = auth.session;
    final code = ref.watch(currentWarehouseProvider);
    final warehouses =
        ref.watch(warehousesProvider(session.companyId)).asData?.value ??
        const [];
    final match = warehouses.where((w) => w.code == code);
    final label = code == null
        ? 'All warehouses'
        : match.isEmpty
        ? code
        : '${match.first.description} · ${match.first.code}';

    return InkWell(
      key: const Key('warehouse_switcher'),
      onTap: () => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => WarehousePickerSheet(
          companyId: session.companyId,
          branchId: session.branchId,
          title: 'Choose warehouse',
          confirmLabel: 'Use warehouse',
          allowAll: true,
          initialCode: code,
          onWarehouseSelected: (c) =>
              ref.read(currentWarehouseProvider.notifier).state = c,
          onAllSelected: () =>
              ref.read(currentWarehouseProvider.notifier).state = null,
        ),
      ),
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        alignment: Alignment.centerLeft,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.warehouse_outlined, size: 16, color: t.primary),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: t.muted,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: t.muted),
          ],
        ),
      ),
    );
  }
}

class _CompanyChip extends ConsumerWidget {
  const _CompanyChip();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final auth = ref.watch(authStateProvider);
    if (auth is! AuthAuthenticated) return const SizedBox.shrink();
    final canSwitch = ref.watch(canSwitchCompanyProvider);
    return InkWell(
      key: const Key('company_switcher'),
      borderRadius: BorderRadius.circular(AppRadii.pill),
      onTap: canSwitch
          ? () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              builder: (_) => const CompanySwitcherSheet(),
            )
          : null,
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        alignment: Alignment.center,
        child: Row(
          children: [
            Icon(Icons.apartment_rounded, size: 16, color: t.primary),
            const SizedBox(width: 6),
            Text(auth.session.companyId, style: TextStyle(color: t.text, fontSize: 13, fontWeight: FontWeight.w700)),
            if (canSwitch) Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: t.muted),
          ],
        ),
      ),
    );
  }
}
