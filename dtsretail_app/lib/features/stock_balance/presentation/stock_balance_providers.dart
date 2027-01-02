import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../product/presentation/providers/product_providers.dart';
import '../../../core/api/dio_client.dart';
import '../../product/presentation/providers/product_insights_providers.dart' show ProductKey;
import '../data/stock_balance_api.dart';
import '../domain/stock_balance.dart';
import '../domain/stock_history.dart';

final stockBalanceApiProvider = Provider((ref) => StockBalanceApi(ref.watch(dioClientProvider)));

/// Today, so that tests can hold the timeline still.
final stockTodayProvider = Provider.autoDispose((ref) => DateTime.now());

final stockItemProvider = FutureProvider.autoDispose.family<StockItem, ProductKey>(
  (ref, key) => ref
      .watch(stockBalanceApiProvider)
      .item(companyId: key.companyId, productTypeCode: key.productTypeCode, productCode: key.productCode),
);

/// The product's whole history, newest first, with balances.
final stockEntriesProvider = FutureProvider.autoDispose.family<List<StockEntry>, ProductKey>((ref, key) async {
  final (item, lines) = await (
    ref.watch(stockItemProvider(key).future),
    ref
        .watch(stockBalanceApiProvider)
        .ledger(companyId: key.companyId, productTypeCode: key.productTypeCode, productCode: key.productCode),
  ).wait;
  return stockEntries(lines, {for (final MapEntry(:key, :value) in item.warehouses.entries) key: value.onHand});
});

class StockListState {
  const StockListState({
    this.items = const [],
    this.total = 0,
    this.page = 0,
    this.isLoading = false,
    this.isLoadingMore = false,
    this.hasMore = false,
    this.error,
  });

  final List<ProductBalance> items;
  final int total;
  final int page;
  final bool isLoading;
  final bool isLoadingMore;
  final bool hasMore;

  /// Set only when the first page failed.
  final Object? error;
}

class StockListNotifier extends StateNotifier<StockListState> {
  StockListNotifier(this._api, this._query) : super(const StockListState(isLoading: true)) {
    refresh();
  }

  final StockBalanceApi _api;
  final StockQuery _query;

  Future<void> refresh() async {
    state = const StockListState(isLoading: true);
    try {
      final result = await _api.search(_query);
      if (!mounted) return;
      state = StockListState(items: result.items, total: result.total, hasMore: !result.isLast);
    } catch (error) {
      if (mounted) state = StockListState(error: error);
    }
  }

  /// Keeps the list when it fails; scrolling near the end tries again.
  Future<void> loadMore() async {
    final now = state;
    if (!now.hasMore || now.isLoadingMore || now.isLoading) return;
    StockListState next({required bool loading, ProductBalancePage? added}) => StockListState(
      items: [...now.items, ...?added?.items],
      total: now.total,
      page: added == null ? now.page : now.page + 1,
      hasMore: added == null || !added.isLast,
      isLoadingMore: loading,
    );
    state = next(loading: true);
    ProductBalancePage? added;
    try {
      added = await _api.search(_query, page: now.page + 1);
    } catch (_) {}
    if (mounted) state = next(loading: false, added: added);
  }
}

final stockListProvider = StateNotifierProvider.autoDispose.family<StockListNotifier, StockListState, StockQuery>(
  (ref, query) {
    // Reload after a product is saved, so titles and covers are current.
    ref.watch(productSavedProvider);
    return StockListNotifier(ref.watch(stockBalanceApiProvider), query);
  },
);
