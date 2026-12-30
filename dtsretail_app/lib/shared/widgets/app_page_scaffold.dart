import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/theme/app_theme.dart';
import '../../features/authentication/presentation/providers/auth_providers.dart';
import '../../features/guided_tour/tour_targets.dart';
import '../../features/profile/user_avatar.dart';
import '../../features/server_status/server_status_banner.dart';
import '../warehouse/current_warehouse.dart';
import '../warehouse/warehouse_providers.dart';
import 'app_bottom_navigation.dart';
import 'app_components.dart';
import 'app_drawer.dart';
import 'app_shell.dart';
import 'company_switcher_sheet.dart';
import 'warehouse_picker_sheet.dart';

/// Icon button in the header (Menu, Alerts, Edit, ...). The label is its
/// tooltip and what a screen reader says.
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

/// Shared shell: one slim header, the page and the bottom navigation. List
/// pages use the menu button; detail and form pages set [showBack].
///
/// Under the title sits either [subtitle] or, without one, the company,
/// warehouse and server status.
class AppPageScaffold extends ConsumerWidget {
  const AppPageScaffold({
    super.key,
    required this.currentPath,
    required this.title,
    required this.body,
    this.subtitle,
    this.status,
    this.showBack = false,
    this.trailing = const [],
    this.floatingActionButton,
    this.showBottomNav = true,
    this.bottomBar,
  });

  final String currentPath;
  final String title;

  /// What the page is about, such as a document number. Also tells the user
  /// that the warehouse cannot be switched here.
  final String? subtitle;

  /// Shown before the header buttons, such as "Open".
  final Widget? status;
  final Widget body;
  final bool showBack;
  final List<AppHeaderAction> trailing;
  final Widget? floatingActionButton;

  /// Off while a document is edited, to leave the room to its items.
  final bool showBottomNav;

  /// Always visible under the page (primary action buttons).
  final Widget? bottomBar;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final docked = DockedMenuScope.of(context);
    final hasNav = showBottomNav && !docked;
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
                child: _HeaderBar(
                  showAvatar: !currentPath.startsWith(HeaderAvatar.path),
                  title: title,
                  subtitle: subtitle,
                  status: status,
                  showBack: showBack,
                  trailing: trailing,
                ),
              ),
            ),
            Divider(height: 1, color: t.border),
            Expanded(
              child: SafeArea(top: false, bottom: !hasNav && bottomBar == null, child: body),
            ),
            if (bottomBar != null)
              Material(
                color: t.surface,
                shape: Border(top: BorderSide(color: t.border)),
                child: SafeArea(
                  top: false,
                  bottom: !hasNav,
                  child: Padding(padding: const EdgeInsets.fromLTRB(12, 10, 12, 10), child: bottomBar),
                ),
              ),
          ],
        ),
        bottomNavigationBar: hasNav ? AppBottomNavigation(currentPath: currentPath) : null,
      ),
    );
  }
}

/// Buttons for [AppPageScaffold.bottomBar]: side by side across a phone, and
/// at the right on a bigger screen.
class BottomActions extends StatelessWidget {
  const BottomActions({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final wide = constraints.maxWidth >= 640;
      return Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          for (final (index, child) in children.indexed) ...[
            if (index > 0) const SizedBox(width: 10),
            if (wide) SizedBox(width: 190, child: child) else Expanded(child: child),
          ],
        ],
      );
    },
  );
}

class _HeaderBar extends StatelessWidget {
  const _HeaderBar({
    required this.showAvatar,
    required this.title,
    required this.subtitle,
    required this.status,
    required this.showBack,
    required this.trailing,
  });

  final String title;
  final String? subtitle;
  final Widget? status;
  final bool showBack;
  final List<AppHeaderAction> trailing;
  final bool showAvatar;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    // The menu is already open beside the screen on tablets.
    final hasLeading = showBack || !DockedMenuScope.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 64),
      child: Padding(
        padding: EdgeInsets.only(left: hasLeading ? 4 : 16, right: 4),
        child: Row(
          children: [
            if (hasLeading)
              _ActionButton(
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
            if (hasLeading) const SizedBox(width: 6),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // The line below is taller than its text, to be easy to tap.
                  Transform.translate(
                    offset: Offset(0, subtitle == null ? 4 : 0),
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(height: 1.2),
                    ),
                  ),
                  if (subtitle case final subtitle?)
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: t.muted, fontSize: 12, height: 1.5),
                    )
                  else
                    const _Workspace(),
                ],
              ),
            ),
            if (status case final status?) Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: status),
            for (final action in trailing) _ActionButton(action: action),
            if (showAvatar) const HeaderLogoutButton(),
            if (showAvatar) const HeaderAvatar(),
          ],
        ),
      ),
    );
  }
}

/// Company, warehouse and server status, each on the one line.
class _Workspace extends StatelessWidget {
  const _Workspace();

  @override
  Widget build(BuildContext context) => const Row(
    children: [
      // The warehouse keeps most of the room; the status can shrink to its dot.
      Flexible(
        flex: 3,
        child: TourTarget(
          id: TourTargetId.workspace,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [_CompanyChip(), Flexible(child: _WarehouseStrip())],
          ),
        ),
      ),
      SizedBox(width: 8),
      Flexible(child: TourTarget(id: TourTargetId.serverStatus, child: ServerStatusIndicator())),
    ],
  );
}

/// Signs out after a quick check, so a stray tap does not end the session.
class HeaderLogoutButton extends ConsumerWidget {
  const HeaderLogoutButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Same rule as the avatar: a page on its own (as in tests) has no session.
    if (!ref.exists(authStateProvider)) return const SizedBox.shrink();
    if (ref.watch(authStateProvider) is! AuthAuthenticated) return const SizedBox.shrink();
    return IconButton(
      key: const Key('header_logout'),
      tooltip: 'Log out',
      constraints: const BoxConstraints.tightFor(width: 44, height: 48),
      icon: Icon(Icons.logout_rounded, size: 22, color: context.tokens.text),
      onPressed: () async {
        final sure = await showDialog<bool>(
          context: context,
          builder: (dialog) => AlertDialog(
            title: const Text('Log out?'),
            content: const Text('You will need to sign in again to use the app.'),
            actions: [
              TextButton(onPressed: () => Navigator.of(dialog).pop(false), child: const Text('Cancel')),
              FilledButton(
                key: const Key('header_logout_confirm'),
                onPressed: () => Navigator.of(dialog).pop(true),
                child: const Text('Log out'),
              ),
            ],
          ),
        );
        if (sure == true) await ref.read(authStateProvider.notifier).logout();
      },
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({required this.action});

  final AppHeaderAction action;

  @override
  Widget build(BuildContext context) {
    final target = action.tourTarget;
    final button = IconButton(
      key: action.key,
      tooltip: action.label,
      constraints: const BoxConstraints.tightFor(width: 48, height: 48),
      onPressed: action.onPressed,
      icon: CountBadge(count: action.badge, child: Icon(action.icon, size: 22, color: context.tokens.text)),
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
      child: SizedBox(
        height: 32,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                ' · $label',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: t.muted,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(width: 2),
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
        height: 32,
        alignment: Alignment.center,
        child: Row(
          children: [
            Text(auth.session.companyId, style: TextStyle(color: t.text, fontSize: 12, fontWeight: FontWeight.w700)),
            if (canSwitch) Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: t.muted),
          ],
        ),
      ),
    );
  }
}
