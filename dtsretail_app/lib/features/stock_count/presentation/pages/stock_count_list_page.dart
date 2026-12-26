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
import '../providers/stock_count_providers.dart';
import '../widgets/stock_count_card.dart';

class StockCountListPage extends ConsumerStatefulWidget {
  const StockCountListPage({super.key});

  @override
  ConsumerState<StockCountListPage> createState() => _StockCountListPageState();
}

class _StockCountListPageState extends ConsumerState<StockCountListPage> {
  int _tab = 0;

  static const _tabs = [
    (null, 'All'),
    ('OPEN', 'Open'),
    ('APPROVED', 'Approved'),
    ('UPDATED', 'Updated'),
    ('POSTED', 'Posted'),
  ];

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authStateProvider);
    if (authState is! AuthAuthenticated) return const SizedBox.shrink();
    final session = authState.session;

    final query = StockCountSearchQuery(
      companyId: session.companyId,
      branchId: session.branchId,
      status: _tabs[_tab].$1,
      warehouse: ref.watch(currentWarehouseProvider),
    );
    final resultAsync = ref.watch(stockCountSearchProvider(query));

    return AppPageScaffold(
      currentPath: '/stock-counts',
      eyebrow: 'Inventory',
      title: 'Stock counts',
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
                    icon: Icons.checklist_rounded,
                    message: 'No stock counts found.',
                    actions: [
                      FilledButton.icon(
                        onPressed: () => _openWarehousePicker(session),
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('Create Stock Count'),
                      ),
                    ],
                  );
                }
                return RefreshIndicator(
                  onRefresh: () => ref.refresh(stockCountSearchProvider(query).future),
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
                    children: [
                      CardGrid(
                        children: [
                          for (final stockCount in result.items)
                            StockCountCard(
                              stockCount: stockCount,
                              onTap: () => context.push(
                                '/stock-counts/${stockCount.companyId}/${stockCount.branchId}/${stockCount.stockcntId}',
                              ),
                            ),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsets.only(top: 18),
                        child: FilledButton.icon(
                          onPressed: () => _openWarehousePicker(session),
                          icon: const Icon(Icons.add_rounded),
                          label: const Text('Create stock count'),
                        ),
                      ),
                    ],
                  ),
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => AppErrorView(
                title: "Couldn't load counts",
                message: error is ApiException ? error.message : 'An unexpected error occurred.',
                onRetry: () => ref.invalidate(stockCountSearchProvider(query)),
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
        onWarehouseSelected: (code) => context.push('/stock-counts/new?whseCode=$code'),
      ),
    );
  }
}
