// lib/features/stock_pick/presentation/pages/stock_pick_list_page.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/api/api_exception.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../shared/warehouse/current_warehouse.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../../../shared/widgets/app_page_scaffold.dart';
import '../../../../shared/widgets/empty_results_view.dart';
import '../../../../shared/widgets/panel_columns.dart';
import '../../../../shared/widgets/warehouse_picker_sheet.dart';
import '../../../authentication/domain/entities/auth_session.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../providers/stock_pick_providers.dart';
import '../widgets/stock_pick_card.dart';

class StockPickListPage extends ConsumerStatefulWidget {
  const StockPickListPage({super.key});

  @override
  ConsumerState<StockPickListPage> createState() => _StockPickListPageState();
}

class _StockPickListPageState extends ConsumerState<StockPickListPage> {
  int _tab = 0;

  static const _tabs = [
    (null, 'All'),
    ('OPEN', 'Open'),
    ('APPROVED', 'Approved'),
    ('CLOSED', 'Closed'),
  ];

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authStateProvider);
    if (authState is! AuthAuthenticated) return const SizedBox.shrink();
    final session = authState.session;

    final query = StockPickSearchQuery(
      companyId: session.companyId,
      branchId: session.branchId,
      status: _tabs[_tab].$1,
      warehouse: ref.watch(currentWarehouseProvider),
    );
    final resultAsync = ref.watch(stockPickSearchProvider(query));

    return AppPageScaffold(
      currentPath: '/stock-picks',
      eyebrow: 'Fulfilment',
      title: 'Stock picks',
      trailing: [
        AppHeaderAction(
          icon: Icons.add_rounded,
          label: 'Create',
          onPressed: () => _openWarehousePicker(session),
        ),
      ],
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
            child: SegmentedTabs(
              labels: [for (final tab in _tabs) tab.$2],
              selected: _tab,
              onChanged: (i) => setState(() => _tab = i),
            ),
          ),
          Expanded(
            child: resultAsync.when(
              data: (result) {
                if (result.items.isEmpty) {
                  return EmptyResultsView(
                    icon: Icons.local_shipping_outlined,
                    message: 'No stock picks found.',
                    actions: [
                      FilledButton.icon(
                        onPressed: () => _openWarehousePicker(session),
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('Create Stock Pick'),
                      ),
                    ],
                  );
                }
                return RefreshIndicator(
                  onRefresh: () => ref.refresh(stockPickSearchProvider(query).future),
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
                    children: [
                      CardGrid(
                        children: [
                          for (final stockPick in result.items)
                            StockPickCard(
                              stockPick: stockPick,
                              onTap: () => context.push(
                                '/stock-picks/${stockPick.companyId}/${stockPick.branchId}/${stockPick.stockPickId}',
                              ),
                            ),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsets.only(top: 18),
                        child: FilledButton.icon(
                          onPressed: () => _openWarehousePicker(session),
                          icon: const Icon(Icons.add_rounded),
                          label: const Text('Create stock pick'),
                        ),
                      ),
                    ],
                  ),
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => AppErrorView(
                title: "Couldn't load picks",
                message: error is ApiException ? error.message : 'An unexpected error occurred.',
                onRetry: () => ref.invalidate(stockPickSearchProvider(query)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openWarehousePicker(AuthSession session) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => WarehousePickerSheet(
        companyId: session.companyId,
        branchId: session.branchId,
        title: 'Select Warehouse',
        confirmLabel: 'Start Pick',
        onWarehouseSelected: (code) => context.push('/stock-picks/new?whseCode=$code'),
      ),
    );
  }
}
