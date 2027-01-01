import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/theme/app_theme.dart';
import '../../core/services/photo_picker.dart';
import 'package:image_picker/image_picker.dart';
import '../../shared/widgets/app_components.dart';
import '../../shared/widgets/app_page_scaffold.dart';
import '../../shared/widgets/app_toast.dart';
import '../../shared/widgets/grouped_list.dart';
import '../../shared/widgets/panel_columns.dart';
import '../authentication/presentation/providers/auth_providers.dart';
import '../authentication/presentation/pages/reset_password_page.dart';
import '../authentication/presentation/providers/biometric_sign_in_provider.dart';
import '../authentication/presentation/widgets/biometric_sign_in_card.dart';
import 'access_list.dart';
import 'profile_api.dart';
import 'profile_sheets.dart';
import 'user_avatar.dart';

/// The signed-in user: picture, contact details, role and what it allows.
class MyProfilePage extends ConsumerStatefulWidget {
  const MyProfilePage({super.key});

  static const path = '/profile';

  @override
  ConsumerState<MyProfilePage> createState() => _MyProfilePageState();
}

class _MyProfilePageState extends ConsumerState<MyProfilePage> {
  bool _photoBusy = false;
  bool _showAllAccess = false;

  Future<void> _changePhoto() async {
    final hasPhoto = ref.read(myAvatarProvider).valueOrNull != null;
    final choice = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take a picture'),
              onTap: () => Navigator.pop(context, 'camera'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(context, 'gallery'),
            ),
            if (hasPhoto)
              ListTile(
                key: const Key('remove_photo'),
                leading: Icon(Icons.delete_outline_rounded, color: context.tokens.dangerFg),
                title: Text('Remove picture', style: TextStyle(color: context.tokens.dangerFg)),
                onTap: () => Navigator.pop(context, 'remove'),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;
    final api = ref.read(profileApiProvider);
    try {
      if (choice == 'remove') {
        setState(() => _photoBusy = true);
        await api.removeAvatar();
      } else {
        final source = choice == 'camera' ? ImageSource.camera : ImageSource.gallery;
        final photo = await ref.read(photoPickerProvider)(context, source, maxSide: 512, quality: 85);
        if (photo == null || !mounted) return;
        setState(() => _photoBusy = true);
        await api.uploadAvatar(photo.bytes, photo.name);
      }
      ref.invalidate(myAvatarProvider);
      if (mounted) {
        showAppToast(
          context,
          title: choice == 'remove' ? 'Picture removed' : 'Picture saved',
          message: 'Shown at the top of every page',
        );
      }
    } catch (error) {
      if (mounted) {
        showAppToast(context, title: 'Picture not saved', message: error.toString(), icon: Icons.error_outline_rounded);
      }
    } finally {
      if (mounted) setState(() => _photoBusy = false);
    }
  }

  Future<void> _edit(Widget sheet, String saved) async {
    if (await showProfileSheet(context, sheet) && mounted) {
      ref.invalidate(myProfileProvider);
      showAppToast(context, title: saved, message: 'Your profile is up to date');
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final auth = ref.watch(authStateProvider);
    final session = auth is AuthAuthenticated ? auth.session : null;
    final profile = ref.watch(myProfileProvider);
    final photo = ref.watch(myAvatarProvider).valueOrNull;
    final roles = ref.watch(roleOptionsProvider).valueOrNull ?? const [];
    final catalog = ref.watch(permissionCatalogProvider).valueOrNull ?? const {};
    final biometricKind = ref.watch(biometricSignInProvider.select((state) => state.kind));
    final me = profile.valueOrNull;
    final name = me?.fullName.isNotEmpty == true ? me!.fullName : (session?.fullName ?? '');
    final roleNames = {for (final role in roles) role.code: role.name};
    final myRoles = (me?.roles ?? [if (session != null && session.roleName.isNotEmpty) session.roleName])
        .map((code) => roleNames[code] ?? code)
        .toList();
    final screens = me == null ? 0 : AccessList.group(me.permissions, catalog).length;

    final hero = Container(
      key: const Key('profile_hero'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: AppColors.brandGradient,
        borderRadius: BorderRadius.circular(AppRadii.card + 4),
        boxShadow: [
          BoxShadow(color: AppColors.primary.withValues(alpha: 0.25), blurRadius: 18, offset: const Offset(0, 8)),
        ],
      ),
      child: Row(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              UserAvatar(name: name, photo: photo, size: 84, ring: true),
              if (_photoBusy)
                const Positioned.fill(
                  child: Center(child: CircularProgressIndicator(color: Colors.white)),
                ),
              Positioned(
                right: -4,
                bottom: -4,
                child: Material(
                  color: Colors.white,
                  shape: const CircleBorder(),
                  elevation: 2,
                  child: IconButton(
                    key: const Key('change_photo'),
                    tooltip: 'Change picture',
                    constraints: const BoxConstraints.tightFor(width: 36, height: 36),
                    padding: EdgeInsets.zero,
                    onPressed: _photoBusy ? null : _changePhoto,
                    icon: const Icon(Icons.photo_camera_outlined, size: 19, color: AppColors.primary),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w700, height: 1.2),
                ),
                const SizedBox(height: 4),
                Text(
                  [
                    session?.loginId,
                    session?.companyId,
                    session?.branchId,
                  ].whereType<String>().where((part) => part.isNotEmpty).join(' · '),
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 13),
                ),
                if (myRoles.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final role in myRoles)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.badge_outlined, size: 15, color: Colors.white),
                              const SizedBox(width: 5),
                              Text(
                                role,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );

    final contact = _Section(
      title: 'Contact',
      child: GroupedRows(
        itemCount: 2,
        itemBuilder: (context, index, place) => index == 0
            ? _DetailRow(
                key: const Key('email_row'),
                place: place,
                icon: Icons.mail_outline_rounded,
                label: 'Email',
                value: me == null ? '…' : (me.email.isEmpty ? 'Add an email' : me.email),
                muted: me?.email.isEmpty ?? true,
                badge: me?.emailVerified == true ? const StatusPill(label: 'Verified', tone: AppTone.success) : null,
                onTap: me == null ? null : () => _edit(EmailSheet(current: me.email), 'Email saved'),
              )
            : _DetailRow(
                key: const Key('phone_row'),
                place: place,
                icon: Icons.phone_outlined,
                label: 'Phone',
                value: me == null ? '…' : (me.phone.isEmpty ? 'Add a phone number' : me.phone),
                muted: me?.phone.isEmpty ?? true,
                onTap: me == null ? null : () => _edit(PhoneSheet(current: me.phone), 'Phone saved'),
              ),
      ),
    );

    final access = _Section(
      title: 'Role and access',
      trailing: screens > 4 ? (_showAllAccess ? 'Show less' : 'See all $screens') : null,
      onTrailingTap: () => setState(() => _showAllAccess = !_showAllAccess),
      child: switch (profile) {
        AsyncError(:final error) => BannerCard(
          tone: AppTone.danger,
          icon: Icons.error_outline_rounded,
          title: 'Could not load your access',
          message: error.toString(),
        ),
        _ when me == null => const SkeletonBox(height: 120),
        _ => AccessList(permissions: me.permissions, catalog: catalog, limit: _showAllAccess ? null : 4),
      },
    );

    final security = _Section(
      title: 'Security',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (biometricKind case final kind?) ...[BiometricSignInCard(kind: kind), const SizedBox(height: 10)],
          GroupedRows(
            itemCount: me?.canManageStaff == true ? 4 : 3,
            itemBuilder: (context, index, place) {
              final rows = [
                if (me?.canManageStaff == true)
                  _DetailRow(
                    key: const Key('staff_row'),
                    place: place,
                    icon: Icons.groups_outlined,
                    label: 'Staff and roles',
                    value: 'Choose the role of each person',
                    muted: true,
                    onTap: () => context.push('${MyProfilePage.path}/staff'),
                  ),
                _DetailRow(
                  key: const Key('password_row'),
                  place: place,
                  icon: Icons.lock_reset_rounded,
                  label: 'Change password',
                  onTap: () => _edit(const PasswordSheet(), 'Password changed'),
                ),
                _DetailRow(
                  key: const Key('reset_password_row'),
                  place: place,
                  icon: Icons.mark_email_read_outlined,
                  label: 'Reset password',
                  value: 'Verify by email',
                  muted: true,
                  onTap: me == null ? null : () async {
                    final reset = await Navigator.of(context).push<bool>(MaterialPageRoute(
                      builder: (_) => ResetPasswordPage(username: me.loginId, savedEmail: me.email),
                    ));
                    if (!mounted || reset != true) return;
                    final messenger = ScaffoldMessenger.of(this.context);
                    await ref.read(authStateProvider.notifier).logout();
                    if (messenger.mounted) {
                      messenger.showSnackBar(const SnackBar(content: Text('Password reset. Sign in with your new password.')));
                    }
                  },
                ),
                _DetailRow(
                  key: const Key('sign_out_row'),
                  place: place,
                  icon: Icons.logout_rounded,
                  label: 'Sign out',
                  danger: true,
                  onTap: () => ref.read(authStateProvider.notifier).logout(),
                ),
              ];
              return rows[index];
            },
          ),
        ],
      ),
    );

    return AppPageScaffold(
      currentPath: MyProfilePage.path,
      title: 'My profile',
      showBack: true,
      showBottomNav: false,
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(myAvatarProvider);
          return ref.refresh(myProfileProvider.future);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
          children: [
            hero,
            const SizedBox(height: 18),
            PanelColumns(gap: 18, left: [contact, security], right: [access], single: [contact, access, security]),
            const SizedBox(height: 8),
            Center(
              child: Text(me?.loginId ?? '', style: TextStyle(color: t.muted, fontSize: 11)),
            ),
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child, this.trailing, this.onTrailingTap});

  final String title;
  final Widget child;
  final String? trailing;
  final VoidCallback? onTrailingTap;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(2, 0, 2, 8),
        child: SectionHeading(title, trailing: trailing, onTrailingTap: onTrailingTap),
      ),
      child,
    ],
  );
}

/// An icon tile, a label with its value under it, and an arrow when it opens something.
class _DetailRow extends StatelessWidget {
  const _DetailRow({
    super.key,
    required this.place,
    required this.icon,
    required this.label,
    this.value,
    this.muted = false,
    this.badge,
    this.danger = false,
    this.onTap,
  });

  final RowPlace place;
  final IconData icon;
  final String label;
  final String? value;
  final bool muted;
  final Widget? badge;
  final bool danger;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final color = danger ? t.dangerFg : t.primary;
    return GroupedRow(
      first: place.first,
      last: place.last,
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: danger ? t.dangerBg : t.tint, borderRadius: BorderRadius.circular(11)),
            child: Icon(icon, size: 20, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: value == null
                ? Text(
                    label,
                    style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: danger ? t.dangerFg : null),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label, style: TextStyle(color: t.muted, fontSize: 12)),
                      const SizedBox(height: 1),
                      Text(
                        value!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: muted ? 13.5 : 14.5,
                          fontWeight: muted ? FontWeight.w500 : FontWeight.w600,
                          color: muted ? t.muted : t.text,
                        ),
                      ),
                    ],
                  ),
          ),
          if (badge case final badge?) ...[const SizedBox(width: 8), badge],
          if (onTap != null && !danger) ...[
            const SizedBox(width: 4),
            Icon(Icons.chevron_right_rounded, size: 20, color: t.muted),
          ],
        ],
      ),
    );
  }
}
