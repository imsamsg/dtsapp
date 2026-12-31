import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/theme/app_theme.dart';
import '../../core/storage/display_storage.dart';
import '../../features/authentication/domain/entities/auth_session.dart';
import '../../features/authentication/presentation/providers/auth_providers.dart';
import '../../features/notifications/presentation/providers/notification_providers.dart';
import '../../features/server_status/server_status_banner.dart';
import '../../features/server_status/server_status.dart';
import '../../features/startup/startup_page.dart';
import 'app_bottom_navigation.dart';
import 'app_components.dart';
import 'company_switcher_sheet.dart';
import 'log_out.dart';

const _resize = Duration(milliseconds: 260);

/// The menu on phones, opened from the header.
class AppDrawer extends StatelessWidget {
  const AppDrawer({super.key, required this.currentPath});

  final String currentPath;

  @override
  Widget build(BuildContext context) {
    return Drawer(
      backgroundColor: context.tokens.surface,
      width: math.min(MediaQuery.sizeOf(context).width * .82, 320),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.horizontal(right: Radius.circular(28))),
      child: SafeArea(child: _Menu(currentPath: currentPath, inDrawer: true, folded: false)),
    );
  }
}

/// The menu on tablets. Always beside the screen; folds down to icons.
class AppSideMenu extends ConsumerWidget {
  const AppSideMenu({super.key, required this.currentPath});

  final String currentPath;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final folded = ref.watch(sideMenuFoldedProvider);
    return Material(
      color: t.surface,
      child: SafeArea(
        right: false,
        child: AnimatedContainer(
          duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : _resize,
          curve: Curves.easeOutCubic,
          width: folded ? 73 : 264,
          decoration: BoxDecoration(
            border: Border(right: BorderSide(color: t.border)),
          ),
          child: _Menu(currentPath: currentPath, inDrawer: false, folded: folded),
        ),
      ),
    );
  }
}

class _Menu extends ConsumerWidget {
  const _Menu({required this.currentPath, required this.inDrawer, required this.folded});

  final String currentPath;
  final bool inDrawer;
  final bool folded;

  static const _pages = [
    (Icons.grid_view_rounded, 'Overview', '/dashboard'),
    (Icons.inventory_2_outlined, 'Products', '/products'),
    (Icons.warehouse_outlined, 'Stock balance', '/stock-balance'),
    (Icons.fact_check_outlined, 'Stock counts', '/stock-counts'),
    (Icons.move_to_inbox_outlined, 'Purchase receive', '/receive'),
    (Icons.local_shipping_outlined, 'Stock picks', '/stock-picks'),
    (Icons.desktop_windows_outlined, 'POS shifts', '/pos-shifts'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authStateProvider);
    final session = auth is AuthAuthenticated ? auth.session : null;

    void open(String path) {
      if (inDrawer) Navigator.of(context).pop();
      if (currentPath != path) context.go(path);
    }

    final rows = <Widget>[
      _title(context, ref),
      if (session != null) _UserCard(session: session, folded: folded),
      if (!inDrawer)
        _Item(
          icon: Icons.qr_code_scanner_rounded,
          label: 'Scan barcode',
          folded: folded,
          filled: true,
          onTap: () => scanProduct(context, ref),
        ),
      _Caption('WORKSPACE', folded: folded),
      for (final (icon, label, path) in _pages)
        _Item(
          icon: icon,
          label: label,
          folded: folded,
          selected: currentPath.startsWith(path),
          onTap: () => open(path),
        ),
      _Caption('ACCOUNT', folded: folded),
      _Item(
        icon: Icons.notifications_none_rounded,
        label: 'Notifications',
        folded: folded,
        selected: currentPath.startsWith('/notifications'),
        badge: ref.watch(unreadCountProvider).valueOrNull ?? 0,
        onTap: () => open('/notifications'),
      ),
      if (session != null && ref.watch(canSwitchCompanyProvider))
        _Item(
          key: const ValueKey('switch-company'),
          icon: Icons.apartment_rounded,
          label: 'Switch company',
          folded: folded,
          onTap: () {
            if (inDrawer) Navigator.of(context).pop();
            showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              constraints: const BoxConstraints(maxWidth: 560),
              builder: (_) => const CompanySwitcherSheet(),
            );
          },
        ),
      _Item(
        icon: Icons.settings_outlined,
        label: 'Settings',
        folded: folded,
        selected: currentPath.startsWith('/settings'),
        onTap: () => open('/settings'),
      ),
      if (session != null)
        _Item(
          key: const ValueKey('menu-logout'),
          icon: Icons.logout_rounded,
          label: 'Log out',
          folded: folded,
          tint: context.tokens.dangerFg,
          onTap: () => confirmLogOut(context, ref),
        ),
    ];
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
            children: [for (final (index, row) in rows.indexed) _Entrance(key: row.key, index: index, child: row)],
          ),
        ),
        _Footer(folded: folded),
      ],
    );
  }

  Widget _title(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    return Row(
      children: [
        if (!folded)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(left: 10),
              child: Text(
                'DTS Retail',
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.clip,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
          ),
        IconButton(
          tooltip: inDrawer
              ? 'Close menu'
              : folded
              ? 'Expand menu'
              : 'Fold menu',
          icon: Icon(
            inDrawer
                ? Icons.close_rounded
                : folded
                ? Icons.menu_rounded
                : Icons.menu_open_rounded,
            color: t.text,
          ),
          onPressed: inDrawer
              ? () => Navigator.of(context).pop()
              : () => ref.read(sideMenuFoldedProvider.notifier).state = !folded,
        ),
      ],
    );
  }
}

/// The foot of the menu: whether the server answers, and the app version.
/// Tapping it checks the server again.
class _Footer extends ConsumerWidget {
  const _Footer({required this.folded});

  final bool folded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    // The app's banner starts the status check; the menu only reads it, so a
    // menu on its own (as in tests) does not start one.
    final state = ref.exists(serverStatusProvider)
        ? ref.watch(serverStatusProvider.select((status) => status.state))
        : ServerState.checking;
    final (_, color) = toneColors(context, serverTone(state));
    final version = ref.watch(appVersionProvider).valueOrNull;
    final dot = Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        boxShadow: [BoxShadow(color: color.withValues(alpha: .45), blurRadius: 6)],
      ),
    );
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: const Key('menu_server_status'),
        onTap: () => ref.read(serverStatusProvider.notifier).check(),
        child: Container(
          decoration: BoxDecoration(border: Border(top: BorderSide(color: t.border))),
          padding: EdgeInsets.symmetric(horizontal: folded ? 0 : 22, vertical: 14),
          child: folded
              ? Tooltip(message: 'Server ${state.label}', child: Center(child: dot))
              : Row(
                  children: [
                    dot,
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        state.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: t.text, fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                    ),
                    Text(
                      version == null ? 'BNext' : 'Version $version',
                      style: TextStyle(color: t.muted, fontSize: 12),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// Fades and slides a row in, each a little after the one above it.
class _Entrance extends StatelessWidget {
  const _Entrance({super.key, required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final delay = index * 35;
    final total = 320 + delay;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      curve: Interval(delay / total, 1, curve: Curves.easeOutCubic),
      child: child,
      builder: (_, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(offset: Offset(-24 * (1 - value), 0), child: child),
      ),
    );
  }
}

class _UserCard extends StatelessWidget {
  const _UserCard({required this.session, required this.folded});

  final AuthSession session;
  final bool folded;

  @override
  Widget build(BuildContext context) {
    final initials = [
      session.firstName,
      session.lastName,
    ].map((name) => name.trim().characters.firstOrNull ?? '').join().toUpperCase();
    return Container(
      margin: const EdgeInsets.only(top: 8, bottom: 12),
      padding: EdgeInsets.symmetric(horizontal: folded ? 4 : 10, vertical: 10),
      decoration: BoxDecoration(
        gradient: AppColors.brandGradient,
        borderRadius: BorderRadius.circular(AppRadii.card),
        boxShadow: const [BoxShadow(color: Color(0x334338CA), blurRadius: 16, offset: Offset(0, 6))],
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white24,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white54),
            ),
            child: Text(
              initials.isEmpty ? '?' : initials,
              style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
          Expanded(
            child: _Foldable(
              folded: folded,
              child: Padding(
                padding: const EdgeInsets.only(left: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      session.fullName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${session.roleName} · ${session.branchId}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Color(0xE6FFFFFF), fontSize: 12.5),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Caption extends StatelessWidget {
  const _Caption(this.text, {required this.folded});

  final String text;
  final bool folded;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 14, 10, 6),
      child: Stack(
        alignment: Alignment.centerLeft,
        children: [
          _Foldable(
            folded: folded,
            child: Text(
              text,
              maxLines: 1,
              softWrap: false,
              style: TextStyle(color: t.muted, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: .8),
            ),
          ),
          if (folded) Divider(height: 1, color: t.border),
        ],
      ),
    );
  }
}

/// Fades out what does not fit beside the icons.
class _Foldable extends StatelessWidget {
  const _Foldable({required this.folded, required this.child});

  final bool folded;
  final Widget child;

  @override
  Widget build(BuildContext context) => ClipRect(
    child: AnimatedOpacity(
      duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : _resize,
      opacity: folded ? 0 : 1,
      child: child,
    ),
  );
}

class _Item extends StatelessWidget {
  const _Item({
    super.key,
    required this.icon,
    required this.label,
    required this.folded,
    required this.onTap,
    this.selected = false,
    this.filled = false,
    this.badge = 0,
    this.tint,
  });

  final IconData icon;

  /// Icon and label colour, such as red for Log out.
  final Color? tint;
  final String label;
  final bool folded;
  final bool selected;

  /// Drawn as the main action rather than as a page.
  final bool filled;

  /// Count shown on the icon. Hidden at zero.
  final int badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final still = MediaQuery.disableAnimationsOf(context);
    final radius = BorderRadius.circular(AppRadii.control);
    final color = filled
        ? Colors.white
        : selected
        ? t.primary
        : tint ?? t.text;
    return Semantics(
      button: true,
      selected: selected,
      child: Tooltip(
        message: folded ? label : '',
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Material(
            color: Colors.transparent,
            borderRadius: radius,
            clipBehavior: Clip.antiAlias,
            child: AnimatedContainer(
              duration: still ? Duration.zero : _resize,
              curve: Curves.easeOutCubic,
              decoration: BoxDecoration(
                color: filled
                    ? t.fill
                    : selected
                    ? t.tint
                    : t.tint.withValues(alpha: 0),
                borderRadius: radius,
              ),
              child: InkWell(
                onTap: onTap,
                child: SizedBox(
                  height: 50,
                  child: Stack(
                    alignment: Alignment.centerLeft,
                    children: [
                      AnimatedContainer(
                        duration: still ? Duration.zero : _resize,
                        curve: Curves.easeOutCubic,
                        width: 4,
                        height: selected ? 24 : 0,
                        decoration: BoxDecoration(
                          color: t.fill,
                          borderRadius: const BorderRadius.horizontal(right: Radius.circular(4)),
                        ),
                      ),
                      Row(
                        children: [
                          SizedBox(
                            width: 48,
                            child: AnimatedScale(
                              duration: still ? Duration.zero : _resize,
                              curve: Curves.easeOutBack,
                              scale: selected ? 1.12 : 1,
                              // Keeps the badge on the icon, not on the edge of the row.
                              child: Center(
                                child: CountBadge(
                                  count: badge,
                                  child: Icon(icon, size: 22, color: filled || selected ? color : tint ?? t.muted),
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: _Foldable(
                              folded: folded,
                              child: Text(
                                label,
                                maxLines: 1,
                                softWrap: false,
                                style: TextStyle(
                                  color: color,
                                  fontSize: 15,
                                  fontWeight: selected || filled ? FontWeight.w700 : FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
