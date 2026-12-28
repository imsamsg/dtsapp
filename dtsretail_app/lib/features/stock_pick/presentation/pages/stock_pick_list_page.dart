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
import '../../../../shared/widgets/grouped_list.dart';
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

    final tab = ref.watch(stockPickTabProvider);
    final query = StockPickSearchQuery(
      companyId: session.companyId,
      branchId: session.branchId,
      status: _tabs[tab].$1,
      warehouse: ref.watch(currentWarehouseProvider),
    );
    final resultAsync = ref.watch(stockPickSearchProvider(query));

    return AppPageScaffold(
      currentPath: '/stock-picks',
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
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: SegmentedTabs(
              labels: [for (final tab in _tabs) tab.$2],
              selected: tab,
              onChanged: (i) => ref.read(stockPickTabProvider.notifier).state = i,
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
                final search = ref.read(stockPickSearchProvider(query).notifier);
                return RefreshIndicator(
                  onRefresh: () => ref.refresh(stockPickSearchProvider(query).future),
                  child: NotificationListener<ScrollUpdateNotification>(
                    onNotification: (scroll) {
                      if (scroll.metrics.extentAfter < 300) search.loadMore();
                      return false;
                    },
                    child: GroupedListView(
                      // Back to the top for another search or a new latest pick.
                      key: ValueKey((query, result.items.first.stockPickId)),
                      footer: search.hasMore
                          ? TextButton(onPressed: search.loadMore, child: const Text('Show more'))
                          : null,
                      itemCount: result.items.length,
                      itemBuilder: (_, index, place) {
                        final stockPick = result.items[index];
                        return StockPickCard(
                          stockPick: stockPick,
                          place: place,
                          onTap: () => context.push(
                            '/stock-picks/${stockPick.companyId}/${stockPick.branchId}/${stockPick.stockPickId}',
                          ),
                        );
                      },
                    ),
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
