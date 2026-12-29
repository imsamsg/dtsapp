import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../app/app.dart';
import '../../../../app/constants/api_constants.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/storage/display_storage.dart';
import '../../../../shared/warehouse/current_warehouse.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../../../shared/widgets/app_page_scaffold.dart';
import '../../../../shared/widgets/company_switcher_sheet.dart';
import '../../../../shared/widgets/grouped_list.dart';
import '../../../../shared/widgets/panel_columns.dart';
import '../../../../shared/widgets/warehouse_picker_sheet.dart';
import '../widgets/profile_card.dart';
import '../../../../shared/widgets/voice/voice_settings_card.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../authentication/presentation/providers/biometric_sign_in_provider.dart';
import '../../../authentication/presentation/widgets/biometric_sign_in_card.dart';
import '../../../guided_tour/guided_tour_storage.dart';
import '../../../server_status/server_status.dart';
import '../../../server_status/server_status_banner.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final server = ref.watch(serverStatusProvider);
    final auth = ref.watch(authStateProvider);
    final session = auth is AuthAuthenticated ? auth.session : null;
    final mode = ref.watch(themeModeProvider);
    final warehouse = ref.watch(currentWarehouseProvider);
    final biometricKind = ref.watch(biometricSignInProvider.select((state) => state.kind));

    final rowSize = ref.watch(rowSizeProvider);
    final productView = ref.watch(productViewProvider);

    return AppPageScaffold(
      currentPath: '/settings',
      title: 'Settings',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 20),
        children: [
          PanelColumns(
            gap: 16,
            left: [
              if (session != null)
                InkWell(
                  key: const Key('settings_profile'),
                  borderRadius: BorderRadius.circular(AppRadii.card),
                  onTap: () => context.push('/profile'),
                  child: ProfileCard(session: session),
                ),
              if (session != null) const _Section(title: 'Voice assistant', children: [VoiceSettingsCard()]),
              _Section(
                title: 'Display',
                children: [
                  _Choice(
                    title: 'Appearance',
                    note: 'Auto follows your device setting.',
                    values: const {ThemeMode.light: 'Light', ThemeMode.dark: 'Dark', ThemeMode.system: 'Auto'},
                    selected: mode,
                    onChanged: (m) => ref.read(themeModeProvider.notifier).state = m,
                  ),
                  const SizedBox(height: 8),
                  _Choice(
                    title: 'Row size',
                    note: 'Compact shows more items on a screen.',
                    values: const {RowSize.compact: 'Compact', RowSize.comfortable: 'Comfortable'},
                    selected: rowSize,
                    onChanged: (size) => ref.read(rowSizeProvider.notifier).state = size,
                  ),
                  const SizedBox(height: 8),
                  _Choice(
                    title: 'Product results',
                    note: 'You can also switch on the Products page.',
                    values: const {ProductView.list: 'List', ProductView.cards: 'Cards'},
                    selected: productView,
                    onChanged: (view) => ref.read(productViewProvider.notifier).state = view,
                  ),
                ],
              ),
            ],
            right: [
              _Section(
                title: 'Workspace',
                children: [
                  _rows([
                    (place) => LinkRow(
                      place: place,
                      icon: Icons.warehouse_outlined,
                      label: 'Default warehouse',
                      value: warehouse ?? 'All',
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
                    if (session != null && ref.watch(canSwitchCompanyProvider))
                      (place) => LinkRow(
                        place: place,
                        icon: Icons.apartment_rounded,
                        label: 'Switch company',
                        value: session.companyId,
                        onTap: () => showModalBottomSheet<void>(
                          context: context,
                          isScrollControlled: true,
                          constraints: const BoxConstraints(maxWidth: 560),
                          builder: (_) => const CompanySwitcherSheet(),
                        ),
                      ),
                  ]),
                ],
              ),
              if (biometricKind case final kind?)
                _Section(title: 'Security', children: [BiometricSignInCard(kind: kind)]),
              _Section(
                title: 'App information',
                children: [
                  _rows([
                    (place) => LinkRow(
                      place: place,
                      icon: serverIcon(server.state),
                      label: server.checkedAt == null
                          ? 'Server status'
                          : 'Server status at ${DateFormat('h:mm a').format(server.checkedAt!)}',
                      trailing: StatusPill(label: server.state.label, tone: serverTone(server.state)),
                      onTap: () => ref.read(serverStatusProvider.notifier).check(),
                    ),
                    (place) =>
                        LinkRow(place: place, icon: Icons.dns_outlined, label: 'Server', value: ApiConstants.baseUrl),
                    (place) => LinkRow(
                      key: const Key('take_tour_again'),
                      place: place,
                      icon: Icons.explore_outlined,
                      label: 'Take the tour again',
                      onTap: () {
                        ref.read(guidedTourRequestProvider.notifier).state++;
                        context.go('/dashboard');
                      },
                    ),
                  ]),
                ],
              ),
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
    );
  }

  Widget _rows(List<Widget Function(RowPlace place)> rows) =>
      GroupedRows(itemCount: rows.length, itemBuilder: (_, index, place) => rows[index](place));
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(padding: const EdgeInsets.fromLTRB(2, 0, 2, 8), child: SectionHeading(title)),
      ...children,
    ],
  );
}

/// A setting with a few values, all in sight.
class _Choice<T> extends StatelessWidget {
  const _Choice({
    required this.title,
    required this.note,
    required this.values,
    required this.selected,
    required this.onChanged,
  });

  final String title;
  final String note;
  final Map<T, String> values;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final options = values.keys.toList();
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          SegmentedTabs(
            labels: values.values.toList(),
            selected: options.indexOf(selected),
            onChanged: (index) => onChanged(options[index]),
          ),
          const SizedBox(height: 6),
          Text(note, style: TextStyle(color: context.tokens.muted, fontSize: 12)),
        ],
      ),
    );
  }
}
