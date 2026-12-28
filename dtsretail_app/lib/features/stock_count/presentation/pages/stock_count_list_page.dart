import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/api/api_exception.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../shared/warehouse/current_warehouse.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../../../shared/widgets/app_page_scaffold.dart';
import '../../../../shared/widgets/empty_results_view.dart';
import '../../../../shared/widgets/grouped_list.dart';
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

    final tab = ref.watch(stockCountTabProvider);
    final query = StockCountSearchQuery(
      companyId: session.companyId,
      branchId: session.branchId,
      status: _tabs[tab].$1,
      warehouse: ref.watch(currentWarehouseProvider),
    );
    final resultAsync = ref.watch(stockCountSearchProvider(query));

    return AppPageScaffold(
      currentPath: '/stock-counts',
      title: 'Stock counts',
      trailing: [
        AppHeaderAction(icon: Icons.add_rounded, label: 'Create', onPressed: () => _openWarehousePicker(session)),
      ],
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: SegmentedTabs(
              labels: [for (final tab in _tabs) tab.$2],
              selected: tab,
              onChanged: (i) => ref.read(stockCountTabProvider.notifier).state = i,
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
                final search = ref.read(stockCountSearchProvider(query).notifier);
                return RefreshIndicator(
                  onRefresh: () => ref.refresh(stockCountSearchProvider(query).future),
                  child: NotificationListener<ScrollUpdateNotification>(
                    onNotification: (scroll) {
                      if (scroll.metrics.extentAfter < 300) search.loadMore();
                      return false;
                    },
                    child: GroupedListView(
                      // Back to the top for another search or a new latest count.
                      key: ValueKey((query, result.items.first.stockcntId)),
                      footer: search.hasMore
                          ? TextButton(onPressed: search.loadMore, child: const Text('Show more'))
                          : null,
                      itemCount: result.items.length,
                      itemBuilder: (_, index, place) {
                        final stockCount = result.items[index];
                        return StockCountCard(
                          stockCount: stockCount,
                          place: place,
                          onTap: () => context.push(
                            '/stock-counts/${stockCount.companyId}/${stockCount.branchId}/${stockCount.stockcntId}',
                          ),
                        );
                      },
                    ),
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
