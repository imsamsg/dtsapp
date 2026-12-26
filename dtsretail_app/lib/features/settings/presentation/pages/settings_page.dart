import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/app.dart';
import '../../../../app/constants/api_constants.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../shared/warehouse/current_warehouse.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../../../shared/widgets/app_page_scaffold.dart';
import '../../../../shared/widgets/company_switcher_sheet.dart';
import '../../../../shared/widgets/panel_columns.dart';
import '../../../../shared/widgets/warehouse_picker_sheet.dart';
import '../widgets/profile_card.dart';
import '../widgets/settings_row.dart';
import '../widgets/theme_picker.dart';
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
    final warehouse = ref.watch(currentWarehouseProvider);
    final biometrics = ref.watch(biometricSignInProvider);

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
                if (session != null) ...[ProfileCard(session: session), const SizedBox(height: 24)],
                Text('Appearance', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 12),
                ThemePicker(mode: mode, onChanged: (m) => ref.read(themeModeProvider.notifier).state = m),
                ],
              ),
            ],
            right: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                Text('Workspace', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 12),
                AppCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      SettingsRow(
                        icon: Icons.warehouse_outlined,
                        title: 'Default warehouse',
                        value: warehouse ?? 'All warehouses',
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
                      ),
                      if (session != null && ref.watch(canSwitchCompanyProvider)) ...[
                        const Divider(indent: 70),
                        SettingsRow(
                          icon: Icons.apartment_rounded,
                          title: 'Switch company',
                          value: 'Now in ${session.companyId}',
                          onTap: () => showModalBottomSheet<void>(
                            context: context,
                            isScrollControlled: true,
                            constraints: const BoxConstraints(maxWidth: 560),
                            builder: (_) => const CompanySwitcherSheet(),
                          ),
                        ),
                      ],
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
                const AppCard(
                  padding: EdgeInsets.zero,
                  child: SettingsRow(icon: Icons.dns_outlined, title: 'Server', value: ApiConstants.baseUrl),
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
