import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/app.dart';
import '../../../../app/constants/api_constants.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../shared/warehouse/current_warehouse.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../../../shared/widgets/app_page_scaffold.dart';
import '../../../../shared/widgets/panel_columns.dart';
import '../../../../shared/widgets/warehouse_picker_sheet.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../authentication/presentation/providers/biometric_sign_in_provider.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final auth = ref.watch(authStateProvider);
    final session = auth is AuthAuthenticated ? auth.session : null;
    final mode = ref.watch(themeModeProvider);
    final followDevice = mode == ThemeMode.system;
    final warehouse = ref.watch(currentWarehouseProvider);
    final biometrics = ref.watch(biometricSignInProvider);

    void setMode(ThemeMode m) => ref.read(themeModeProvider.notifier).state = m;

    return AppPageScaffold(
      currentPath: '/settings',
      eyebrow: 'Your workspace',
      title: 'Settings',
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          PanelColumns(
            gap: 24,
            left: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                if (session != null) ...[
                  AppCard(
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 24,
                          backgroundColor: t.tint,
                          child: Text(
                            (session.firstName.isEmpty ? '?' : session.firstName[0]).toUpperCase() +
                                (session.lastName.isEmpty ? '' : session.lastName[0].toUpperCase()),
                            style: TextStyle(color: t.primary, fontWeight: FontWeight.w700),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(session.fullName, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                              const SizedBox(height: 2),
                              Text('${session.loginId} · ${session.roleName}', style: TextStyle(color: t.muted, fontSize: 13)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
                Text('Appearance', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 4),
                Text('Choose a comfortable appearance for your shift.', style: TextStyle(color: t.muted, fontSize: 13)),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _ThemeOption(
                        label: 'Light',
                        icon: Icons.light_mode_outlined,
                        preview: AppTokens.light,
                        selected: mode == ThemeMode.light,
                        onTap: () => setMode(ThemeMode.light),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _ThemeOption(
                        label: 'Dark',
                        icon: Icons.dark_mode_outlined,
                        preview: AppTokens.dark,
                        selected: mode == ThemeMode.dark,
                        onTap: () => setMode(ThemeMode.dark),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                AppCard(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Follow device theme', style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text("Use your phone's appearance setting", style: TextStyle(color: t.muted, fontSize: 12)),
                    value: followDevice,
                    onChanged: (value) => setMode(
                      value
                          ? ThemeMode.system
                          : (MediaQuery.platformBrightnessOf(context) == Brightness.dark ? ThemeMode.dark : ThemeMode.light),
                    ),
                  ),
                ),
                ],
              ),
            ],
            right: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                Text('Warehouse', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 12),
                AppCard(
                  onTap: session == null
                      ? null
                      : () => showModalBottomSheet<void>(
                          context: context,
                          isScrollControlled: true,
                          builder: (_) => WarehousePickerSheet(
                            companyId: session.companyId,
                            branchId: session.branchId,
                            title: 'Default warehouse',
                            confirmLabel: 'Use warehouse',
                            initialCode: warehouse,
                            onWarehouseSelected: (c) => ref.read(currentWarehouseProvider.notifier).state = c,
                          ),
                        ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Default warehouse', style: TextStyle(color: t.muted, fontSize: 12)),
                            const SizedBox(height: 2),
                            Text(warehouse ?? 'All warehouses', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                            const SizedBox(height: 4),
                            Text(
                              'Used when you next sign in or start a document.',
                              style: TextStyle(color: t.muted, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.keyboard_arrow_down_rounded, color: t.muted),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                if (biometrics.isAvailable) ...[
                  Text('Security', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 12),
                  AppCard(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Fingerprint or face sign-in', style: TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(
                        biometrics.isOn
                            ? 'On for ${biometrics.username}. Turning it off removes the saved password.'
                            : 'To turn it on, log out and tick the box on the sign-in page.',
                        style: TextStyle(color: t.muted, fontSize: 12),
                      ),
                      value: biometrics.isOn,
                      // Turning on needs the password, so that happens at sign-in.
                      onChanged: biometrics.isOn ? (_) => ref.read(biometricSignInProvider.notifier).turnOff() : null,
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
                Text('App information', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 12),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (session != null) ...[
                        KeyValueRow('Company', session.companyId),
                        KeyValueRow('Branch', session.branchId),
                      ],
                      const Divider(height: 24),
                      Text('API environment', style: TextStyle(color: t.muted, fontSize: 13)),
                      const SizedBox(height: 4),
                      Text(ApiConstants.baseUrl, style: TextStyle(color: t.text, fontSize: 12)),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                TintedButton(
                  key: const Key('logout_button'),
                  label: 'Log out',
                  icon: Icons.logout_rounded,
                  tone: AppTone.danger,
                  onPressed: () => ref.read(authStateProvider.notifier).logout(),
                ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ThemeOption extends StatelessWidget {
  const _ThemeOption({
    required this.label,
    required this.icon,
    required this.preview,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final AppTokens preview;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return AppCard(
      selected: selected,
      onTap: onTap,
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 72,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: preview.bg, borderRadius: BorderRadius.circular(AppRadii.control)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(icon, size: 12, color: preview.primary),
                    const SizedBox(width: 6),
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(color: preview.text, borderRadius: BorderRadius.circular(2)),
                    ),
                  ],
                ),
                const Spacer(),
                Container(
                  height: 14,
                  decoration: BoxDecoration(color: preview.tint, borderRadius: BorderRadius.circular(4)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700))),
              Icon(
                selected ? Icons.check_circle_outline_rounded : Icons.radio_button_unchecked_rounded,
                color: selected ? t.primary : t.muted,
                size: 20,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
