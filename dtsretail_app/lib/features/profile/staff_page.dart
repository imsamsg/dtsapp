import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme/app_theme.dart';
import '../../shared/widgets/app_components.dart';
import '../../shared/widgets/app_page_scaffold.dart';
import '../../shared/widgets/app_toast.dart';
import '../../shared/widgets/grouped_list.dart';
import 'access_list.dart';
import 'profile_api.dart';
import 'user_avatar.dart';

/// Admins: everyone who can sign in, and the role each one has.
class StaffPage extends ConsumerStatefulWidget {
  const StaffPage({super.key});

  static const path = '/profile/staff';

  @override
  ConsumerState<StaffPage> createState() => _StaffPageState();
}

class _StaffPageState extends ConsumerState<StaffPage> {
  final _search = TextEditingController();
  String _query = '';
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onSearch(String text) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) setState(() => _query = text.trim());
    });
  }

  Future<void> _open(StaffMember member) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => StaffRoleSheet(member: member),
    );
    if (saved == true && mounted) {
      ref.invalidate(staffSearchProvider(_query));
      ref.invalidate(roleOptionsProvider);
      showAppToast(context, title: 'Role saved', message: '${member.name} has the new access from their next action');
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final staff = ref.watch(staffSearchProvider(_query));
    final roles = ref.watch(roleOptionsProvider).valueOrNull ?? const [];
    final roleNames = {for (final role in roles) role.code: role.name};
    return AppPageScaffold(
      currentPath: StaffPage.path,
      title: 'Staff',
      subtitle: 'Admins only',
      showBack: true,
      showBottomNav: false,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
            child: AppSearchField(
              key: const Key('staff_search'),
              controller: _search,
              hint: 'Search name or login',
              onChanged: _onSearch,
            ),
          ),
          Expanded(
            child: switch (staff) {
              AsyncError(:final error) => Padding(
                padding: const EdgeInsets.all(12),
                child: BannerCard(
                  tone: AppTone.danger,
                  icon: Icons.error_outline_rounded,
                  title: 'Could not load staff',
                  message: error.toString(),
                ),
              ),
              AsyncData(:final value) when value.isEmpty => Center(
                child: Text('No one matches "$_query"', style: TextStyle(color: t.muted)),
              ),
              AsyncData(:final value) => ListView(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
                children: [
                  GroupedRows(
                    itemCount: value.length,
                    itemBuilder: (context, index, place) {
                      final member = value[index];
                      final names = member.roleCodes.map((code) => roleNames[code] ?? code).join(', ');
                      return GroupedRow(
                        key: Key('staff_${member.loginId}'),
                        first: place.first,
                        last: place.last,
                        onTap: () => _open(member),
                        child: Row(
                          children: [
                            UserAvatar(name: member.name, size: 40),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    member.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
                                  ),
                                  Text(
                                    [member.loginId, if (names.isNotEmpty) names else 'No role'].join(' · '),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(color: t.muted, fontSize: 12.5),
                                  ),
                                ],
                              ),
                            ),
                            if (!member.enabled) const StatusPill(label: 'Off', tone: AppTone.neutral),
                            Icon(Icons.chevron_right_rounded, color: t.muted),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ),
              _ => const Center(child: CircularProgressIndicator()),
            },
          ),
        ],
      ),
    );
  }
}

/// Pick a staff member's roles. Permissions come with the roles and are shown, not changed.
class StaffRoleSheet extends ConsumerStatefulWidget {
  const StaffRoleSheet({super.key, required this.member});

  final StaffMember member;

  @override
  ConsumerState<StaffRoleSheet> createState() => _StaffRoleSheetState();
}

class _StaffRoleSheetState extends ConsumerState<StaffRoleSheet> {
  StaffAccess? _access;
  Set<String> _selected = {};
  Object? _loadError;
  String? _saveError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final access = await ref.read(profileApiProvider).staffAccess(widget.member.loginId);
      if (!mounted) return;
      setState(() {
        _access = access;
        _selected = {...access.roleCodes};
      });
    } catch (error) {
      if (mounted) setState(() => _loadError = error);
    }
  }

  Future<void> _save() async {
    final access = _access;
    if (access == null) return;
    setState(() {
      _saving = true;
      _saveError = null;
    });
    try {
      await ref.read(profileApiProvider).saveRoles(access, _selected);
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) setState(() => _saveError = error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final roles = ref.watch(roleOptionsProvider);
    final catalog = ref.watch(permissionCatalogProvider).valueOrNull ?? const {};
    final permissionSets = [for (final code in _selected) ref.watch(rolePermissionsProvider(code))];
    final permissions = {for (final set in permissionSets) ...?set.valueOrNull};
    final loadingPermissions = permissionSets.any((set) => set.isLoading);
    final changed = _access != null && !_sameSet(_access!.roleCodes, _selected);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, scroll) => Column(
        children: [
          Expanded(
            child: ListView(
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              children: [
                Row(
                  children: [
                    UserAvatar(name: widget.member.name, size: 52),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(widget.member.name, style: Theme.of(context).textTheme.titleLarge),
                          Text(widget.member.loginId, style: TextStyle(color: t.muted, fontSize: 13)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                const SectionHeading('Role'),
                const SizedBox(height: 8),
                if (_loadError != null || roles.hasError)
                  BannerCard(
                    tone: AppTone.danger,
                    icon: Icons.error_outline_rounded,
                    title: 'Could not load roles',
                    message: (_loadError ?? roles.error).toString(),
                  )
                else if (_access == null || !roles.hasValue)
                  const SkeletonBox(height: 160)
                else
                  for (final role in roles.value!) ...[
                    _RoleTile(
                      role: role,
                      selected: _selected.contains(role.code),
                      onTap: () => setState(() {
                        _selected = _selected.contains(role.code)
                            ? ({..._selected}..remove(role.code))
                            : {..._selected, role.code};
                      }),
                    ),
                    const SizedBox(height: 8),
                  ],
                const SizedBox(height: 10),
                SectionHeading('Permissions', trailing: '${permissions.length} in total'),
                const SizedBox(height: 4),
                Text(
                  'Permissions belong to the role, so everyone with the role gets the same.',
                  style: TextStyle(color: t.muted, fontSize: 12.5),
                ),
                const SizedBox(height: 8),
                if (loadingPermissions)
                  const SkeletonBox(height: 100)
                else
                  AccessList(permissions: permissions, catalog: catalog),
              ],
            ),
          ),
          Material(
            color: t.surface,
            shape: Border(top: BorderSide(color: t.border)),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_saveError case final error?)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(error, style: TextStyle(color: t.dangerFg, fontSize: 13)),
                      ),
                    FilledButton(
                      key: const Key('save_roles'),
                      onPressed: changed && !_saving ? _save : null,
                      child: _saving
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.4))
                          : const Text('Save changes'),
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

bool _sameSet(Set<String> a, Set<String> b) => a.length == b.length && a.containsAll(b);

class _RoleTile extends StatelessWidget {
  const _RoleTile({required this.role, required this.selected, required this.onTap});

  final RoleOption role;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return AppCard(
      key: Key('role_${role.code}'),
      selected: selected,
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: selected ? t.primary : Colors.transparent,
              border: Border.all(color: selected ? t.primary : t.border, width: 2),
            ),
            child: selected ? const Icon(Icons.check_rounded, size: 15, color: Colors.white) : null,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(role.name, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
                Text(
                  '${role.permissionCount} permissions · ${role.userCount} ${role.userCount == 1 ? 'person' : 'people'}',
                  style: TextStyle(color: t.muted, fontSize: 12.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
